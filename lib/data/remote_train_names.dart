import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../config/supabase_config.dart';
import 'train_name_catalog.dart';

/// Names learned from the server, and remembered on this device.
///
/// WHERE THIS SITS. [TrainNameCatalog] ships 4,861 names in an asset built from a
/// 2016 dataset, which is breadth without currency: it has no entry for anything
/// newer (20901 Vande Bharat is absent) and its station names predate the
/// renamings. RailRadar has the current full name but costs one request per train
/// against a 50/day budget, so it can never name a search result.
///
/// The `train-names` Edge Function closes that gap. It serves names RailRadar
/// already supplied for OTHER users' route fetches — one request for a whole
/// result list, no RailRadar quota spent, shared across everyone. See
/// `supabase/functions/train-names/index.ts`.
///
/// STRICTLY ADDITIVE, AND THAT IS THE DESIGN CONSTRAINT. The games and the offline
/// tracking layer exist because this app is used in dead zones; a name lookup must
/// never be something a screen waits on. So:
///
///  * [warm] is fire-and-forget. Nothing awaits a render on it.
///  * Every failure path — no Supabase, no network, function not deployed, table
///    not migrated — returns quietly and leaves the bundled name in place.
///  * What it does learn is persisted, so the second time a train is seen the
///    name is available with the radio off.
class RemoteTrainNames {
  const RemoteTrainNames._();

  /// Versioned like `recent_trains_v2` and `game_scores_v1`.
  static const String storageKey = 'learned_train_names_v1';

  /// Matches `MAX_TRAIN_NUMBERS` in
  /// `supabase/functions/_shared/train_names.ts`. Asking for more is not an error
  /// there — the extras are ignored — but batching to the same bound keeps the
  /// two honest about each other.
  static const int maxPerRequest = 60;

  /// Number → name, merged from storage and from every response this run.
  static Map<String, String> _cache = const {};

  /// Numbers already asked about this run, whether or not they came back.
  ///
  /// Stops a repeated search for the same route re-asking for names the server has
  /// already said it does not know. Cleared only by a restart, which is the right
  /// scope: a name the server learns mid-session is not urgent.
  static final Set<String> _asked = <String>{};

  static bool _loaded = false;

  /// Reads the persisted names. Safe to call repeatedly.
  static Future<void> load(SharedPreferences? prefs) async {
    if (_loaded) return;
    _loaded = true;
    final raw = prefs?.getString(storageKey);
    if (raw == null || raw.trim().isEmpty) return;
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! Map) return;
      final out = <String, String>{};
      for (final entry in decoded.entries) {
        final number = entry.key.toString().trim();
        final name = entry.value?.toString().trim() ?? '';
        if (number.isEmpty || name.isEmpty) continue;
        out[number] = name;
      }
      _cache = out;
      debugPrint('[RemoteTrainNames] ${out.length} learned names restored');
    } catch (e) {
      debugPrint('[RemoteTrainNames] could not read stored names: $e');
    }
  }

  /// A learned name for [trainNumber], or null.
  ///
  /// Synchronous, so [resolveTrainName] can consult it without becoming async.
  static String? lookup(String trainNumber) {
    final key = trainNumber.trim();
    if (key.isEmpty) return null;
    return _cache[key];
  }

  /// Asks the server for any of [trainNumbers] not already known, and stores what
  /// comes back.
  ///
  /// FIRE AND FORGET. Returns the numbers that were newly learned so a caller can
  /// rebuild if it wants to, but callers are not required to await it and the
  /// search path deliberately does not.
  static Future<Set<String>> warm(
    Iterable<String> trainNumbers, {
    SharedPreferences? prefs,
  }) async {
    if (!SupabaseConfig.isConfigured) return const {};

    final wanted = <String>[];
    for (final raw in trainNumbers) {
      final number = raw.trim();
      if (number.isEmpty) continue;
      // Already answered or already asked this session.
      if (_cache.containsKey(number)) continue;
      if (_asked.contains(number)) continue;
      wanted.add(number);
      if (wanted.length >= maxPerRequest) break;
    }
    if (wanted.isEmpty) return const {};

    _asked.addAll(wanted);

    try {
      final res = await Supabase.instance.client.functions.invoke(
        'train-names',
        body: {'train_numbers': wanted},
      );
      final data = res.data;
      if (data is! Map) return const {};
      final names = data['names'];
      if (names is! Map) return const {};

      final learned = <String, String>{};
      for (final entry in names.entries) {
        final number = entry.key.toString().trim();
        final name = entry.value?.toString().trim() ?? '';
        if (number.isEmpty || name.isEmpty) continue;
        if (_cache[number] == name) continue;
        learned[number] = name;
      }
      if (learned.isEmpty) return const {};

      _cache = {..._cache, ...learned};
      await _persist(prefs);
      debugPrint('[RemoteTrainNames] learned ${learned.length} name(s) '
          'for ${wanted.length} asked');
      return learned.keys.toSet();
    } catch (e) {
      // Offline, function not deployed, table not migrated, anything else. The
      // bundled name stands and the screen is unaffected.
      debugPrint('[RemoteTrainNames] lookup unavailable: $e');
      return const {};
    }
  }

  static Future<void> _persist(SharedPreferences? prefs) async {
    if (prefs == null) return;
    try {
      await prefs.setString(storageKey, jsonEncode(_cache));
    } catch (e) {
      debugPrint('[RemoteTrainNames] persist failed: $e');
    }
  }

  /// Test hook: seed the cache without touching storage or the network.
  @visibleForTesting
  static void overrideForTest(Map<String, String>? names) {
    _cache = names ?? const {};
    _loaded = names != null;
    _asked.clear();
  }

  /// Test hook: how many names are held.
  @visibleForTesting
  static int get count => _cache.length;
}
