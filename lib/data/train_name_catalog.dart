import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart' show rootBundle;

import '../models/train_summary.dart';
import '../utils/train_name.dart';
import 'remote_train_names.dart';

/// Lookup of train number → readable full name, from the bundled asset.
///
/// WHY THIS EXISTS. Every provider the app talks to returns Indian Railways'
/// 16-character name field: `CAPE SBC EXPRESS`, `TVCN MYS EXP`, `QLN UBL SPL`,
/// `TVCN SMVB SPL`. That is the operator's own string and it is what a ticket
/// prints, but it is not readable to a passenger scanning a results list, which
/// is how this was reported. RailKit has no longer form to ask for — the field
/// truncates mid-word (`RAJDHANI EXPRES`, `BRINDAVAN SF EX`), so there is nothing
/// to fetch. This asset is the breadth answer: one local map, no request, no
/// quota, available offline and on the very first search.
///
/// WHAT IT IS NOT. Not the railway's current official string. The source was
/// gathered in 2016, so it predates the station renamings (applied mechanically
/// by the generator) and has no entry for anything newer — 20901 Vande Bharat is
/// absent. Coverage is 4,861 five-digit numbers of roughly 14,000 services.
/// See `tool/generate_train_names.dart` for the full provenance.
///
/// PRECEDENCE. This is the middle tier, not the top one. RailRadar carries the
/// current name (`KSR Bengaluru Express`) and outranks this wherever it has been
/// fetched; see [TrainNameSource] in `recent_trains_service.dart`. Below this
/// tier, [resolveTrainName] falls back to expanding the provider's own
/// abbreviation, and below that to the provider string verbatim. A miss is
/// therefore never worse than the behaviour this replaced.
///
/// Mirrors [StationCoords]: one static cache, parsed once, synchronous lookups
/// afterwards so mappers on hot paths need no `await`.
class TrainNameCatalog {
  const TrainNameCatalog._();

  static const String assetPath = 'assets/data/train_names.json';

  /// Parsed once per app run.
  static Map<String, String>? _cache;

  /// True when the asset has already been parsed, so callers can avoid an
  /// `await` on a hot path.
  static bool get isLoaded => _cache != null;

  /// How many names are loaded. Zero before [load] completes.
  static int get count => _cache?.length ?? 0;

  /// The parsed map, loading it on first use.
  ///
  /// Throws only if the asset is unreadable; callers that must not fail should
  /// use [tryLoad].
  static Future<Map<String, String>> load() async {
    final cached = _cache;
    if (cached != null) return cached;

    final raw = await rootBundle.loadString(assetPath);
    final decoded = jsonDecode(raw);
    if (decoded is! Map) {
      throw const FormatException('train_names.json is not a JSON object');
    }
    // `{ meta: {...}, names: { "16525": "..." } }`. The meta block records the
    // source and licence and is deliberately not merged into the lookup.
    final names = decoded['names'];
    if (names is! Map) {
      throw const FormatException('train_names.json has no `names` object');
    }

    final out = <String, String>{};
    for (final entry in names.entries) {
      final number = entry.key.toString().trim();
      final name = entry.value?.toString().trim() ?? '';
      if (number.isEmpty || name.isEmpty) continue;
      out[number] = name;
    }
    _cache = out;
    return out;
  }

  /// Load that never throws. Returns an empty map when the asset is missing or
  /// malformed, so a name lookup degrades to the provider's string instead of
  /// taking down the screen that asked for it.
  ///
  /// The empty result is CACHED. A `rootBundle` miss is not transient — the asset
  /// is either in the bundle or it is not — and retrying per lookup turned one
  /// missing asset into a log line on every mapped row.
  static Future<Map<String, String>> tryLoad() async {
    try {
      return await load();
    } catch (e) {
      debugPrint('[TrainNameCatalog] asset unavailable, falling back to '
          'provider names: $e');
      _cache = const <String, String>{};
      return _cache!;
    }
  }

  /// Synchronous lookup, valid only after [load]/[tryLoad] has completed.
  ///
  /// Returns null for an unknown number — including before the asset has
  /// loaded — which callers must treat as "use the provider's name".
  static String? lookup(String trainNumber) {
    final key = trainNumber.trim();
    if (key.isEmpty) return null;
    return _cache?[key];
  }

  /// Test hook: seed the cache without touching the asset bundle.
  @visibleForTesting
  static void overrideForTest(Map<String, String>? names) {
    _cache = names;
  }
}

/// The best readable name available for [trainNumber], given what a provider
/// said.
///
/// THE ONE PLACE THE TIERS ARE DECIDED, so no screen has to know the order and
/// none of them can disagree — the bug this replaced was four screens each
/// picking a different provider's string.
///
///  1. A name learned from the server ([RemoteTrainNames]), which is RailRadar's
///     CURRENT name for the train, shared across users and cached on this device.
///     Ranked above the bundled asset because the asset's source is from 2016.
///  2. The bundled catalog, when it has this number.
///  3. Otherwise the provider's own name with its abbreviations expanded —
///     `TVCN SMVB SPL` becomes `TVCN SMVB Special`. Partial, but strictly more
///     readable, and [expandTrainName] refuses anything it cannot do safely.
///  4. Otherwise the provider's string, verbatim.
///
/// RailRadar's name as it arrives LIVE on the route path is still not a tier here:
/// it is applied by the tracking controller, which knows it came from a payload
/// fetched this minute rather than from a cache of any age.
///
/// [providerName] may be empty; the result is then the best cached name, or
/// `Train <number>` so a card is never blank.
String resolveTrainName(String trainNumber, String providerName) {
  final fromRemote = RemoteTrainNames.lookup(trainNumber);
  if (fromRemote != null && fromRemote.isNotEmpty) return fromRemote;

  final fromCatalog = TrainNameCatalog.lookup(trainNumber);
  if (fromCatalog != null && fromCatalog.isNotEmpty) return fromCatalog;

  final provider = providerName.trim();
  if (provider.isEmpty) {
    final number = trainNumber.trim();
    return number.isEmpty ? 'Train' : 'Train $number';
  }
  return expandTrainName(provider) ?? provider;
}


/// The same row with its name re-resolved through the tiers above.
///
/// FOR THE MOMENT A NAME ARRIVES LATE. [RemoteTrainNames.warm] is deliberately not
/// awaited by the search — a name lookup must never delay a result list — so rows
/// are first built with whatever was known locally. When the server answers a
/// moment later, the list is mapped through this rather than re-fetched, which
/// costs no request and touches only the label.
///
/// Returns the identical instance when nothing changed, so a caller can skip the
/// rebuild by identity.
TrainSummary withResolvedName(TrainSummary row) {
  final name = resolveTrainName(row.number, row.name);
  if (name == row.name) return row;
  return TrainSummary(
    number: row.number,
    name: name,
    fromCode: row.fromCode,
    fromName: row.fromName,
    toCode: row.toCode,
    toName: row.toName,
    departure: row.departure,
    arrival: row.arrival,
    duration: row.duration,
    daysLabel: row.daysLabel,
    type: row.type,
    arrivalDayOffset: row.arrivalDayOffset,
    runningDaysMask: row.runningDaysMask,
    runsUntilLabel: row.runsUntilLabel,
  );
}
