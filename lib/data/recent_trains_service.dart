import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../models/train_summary.dart';
import 'language_controller.dart' show sharedPreferencesProvider;

/// Where a stored recent's NAME came from, worst first.
///
/// THE ORDER WAS DELIBERATELY REVERSED, AND THE OLD REASONING IS WORTH KEEPING.
/// This enum used to hold two values and rank `railkit` top, because RailKit's
/// string is what a ticket prints and what a platform board shows: 16525 is
/// `CAPE SBC EXPRESS` in every RailKit endpoint, and a card reading
/// "KSR Bengaluru Express" was reported as wrong on exactly that ground.
///
/// It was reported the other way round afterwards, and the second report is the
/// one that governs. RailKit's field is 16 characters and truncates mid-word
/// (`RAJDHANI EXPRES`, `BRINDAVAN SF EX`); a results list of fifteen rows reading
/// `TVCN SMVB SPL` / `QLN UBL SPL` is not something a passenger can scan. So the
/// abbreviation is now the FLOOR rather than the ceiling, and the ranking prefers
/// whichever source carries a readable full name.
///
/// What has not changed is the mechanic: a name may only ever be UPGRADED. The
/// snapshot in storage still cannot be quietly overwritten by a lower-confidence
/// source, which is what made a wrong name survive every relaunch.
enum TrainNameSource {
  /// Provenance not established: a pre-v2 entry, or a row from a source that
  /// did not say where its name came from.
  unverified,

  /// Indian Railways' own 16-character abbreviated field, as returned by every
  /// RailKit endpoint (`trackTrain`, `getAvailability`,
  /// `searchTrainBetweenStations` — all three verified against captured
  /// payloads). True to the ticket, but abbreviated and sometimes truncated.
  railkit,

  /// The bundled `assets/data/train_names.json` catalog — a readable full name
  /// for 4,861 numbers, available offline and with no request. Outranks
  /// [railkit] because it is the readable form; ranked below [remote] and
  /// [railradar] because the source dataset is from 2016. See [TrainNameCatalog].
  catalog,

  /// A name served by the `train-names` Edge Function from the shared
  /// `train_names` table — RailRadar's name, learned from a route fetch some
  /// other user's session already paid for, and held on a bounded 90-day TTL.
  ///
  /// BETWEEN THE TWO ON PURPOSE. The content is RailRadar's current full name, so
  /// it outranks the 2016 bundled catalog outright. It ranks below [railradar]
  /// because it is a cache of unknown age rather than a payload fetched this
  /// minute, and the ranking's whole job is to prefer the fresher provenance when
  /// the app happens to hold both. See [RemoteTrainNames].
  remote,

  /// RailRadar's current name for the train, read from a `train-route-detail`
  /// payload the app fetched anyway — `KSR Bengaluru Express`,
  /// `Mangaluru Central Mail`. Both current and full, so it wins outright.
  railradar;

  /// Whether a name from this source may overwrite one already stored as
  /// [other]. railradar(4) > remote(3) > catalog(2) > railkit(1) >
  /// unverified(0).
  ///
  /// Ordering is by declaration order, but nothing PERSISTS the index: entries
  /// store `TrainNameSource.name` and unknown strings read back as [unverified]
  /// (see `_sourceFromMap`). That is what made inserting [remote] in the middle
  /// safe rather than a storage migration.
  bool outranks(TrainNameSource other) => index > other.index;
}

/// Trains the user has actually opened, most recent first.
///
/// Persisted with `shared_preferences` (unlike [recentStationsProvider], which
/// is in-memory) because a "recent" list that empties on every app launch is
/// useless — the point is to get straight back to the train you were following.
///
/// Stores a snapshot of the [TrainSummary] rather than just the number, so the
/// card renders instantly offline with no API call. Times/running-days in an old
/// entry are whatever the source said when it was viewed; opening the train
/// re-fetches live data, so nothing stale is ever presented as live.
///
/// TWO THINGS THAT SNAPSHOT DOES NOT GET TO CLAIM.
///
///  1. The NAME is provenance-tagged and only ever upgraded, never silently
///     replaced — see [TrainNameSource] and [updateName]. The ranking there was
///     reversed once already; what survives both versions is that a stored name
///     is replaced only by a better-sourced one, because a snapshot was
///     otherwise being replayed as though it were current and a wrong name
///     survived every relaunch.
///  2. The dim states ("already departed", "not running today") are NOT computed
///     for these cards at all. They are derived from the stored departure time and
///     running-days mask, which describe the day the entry was captured, and a
///     rider acts on them. `TrainResultCard.fromSnapshot` turns them off; a fresh
///     search still computes them.
final recentTrainsProvider =
    NotifierProvider<RecentTrainsNotifier, List<TrainSummary>>(
  RecentTrainsNotifier.new,
);

class RecentTrainsNotifier extends Notifier<List<TrainSummary>> {
  /// BUMPED FROM `recent_trains_v1`. Every v1 entry holds an untagged name of
  /// unknown provenance, and some hold names no provider returns — the reason
  /// this feature was investigated at all. There is nothing worth migrating: a
  /// recent is a convenience, and it rebuilds the moment the user opens a train.
  /// The old key is deleted on first load rather than left orphaned in storage.
  static const String _key = 'recent_trains_v2';

  /// The key this replaced. Read never, deleted once.
  static const String _legacyKey = 'recent_trains_v1';

  /// Matches the 6-item cap used for recent stations.
  static const int maxEntries = 6;

  SharedPreferences? get _prefs => ref.read(sharedPreferencesProvider);

  /// Name provenance per train number, parallel to [state].
  ///
  /// Kept beside the list rather than on [TrainSummary]: that model is a plain
  /// view model shared by nine construction sites, and none of the others has any
  /// use for a storage concern.
  final Map<String, TrainNameSource> _nameSources = {};

  @override
  List<TrainSummary> build() => _load();

  List<TrainSummary> _load() {
    final prefs = _prefs;
    // One-time cleanup of the superseded key. Not conditional on v2 existing:
    // whether or not this device has anything stored, v1 has nothing to offer.
    if (prefs != null && prefs.containsKey(_legacyKey)) {
      prefs.remove(_legacyKey);
      debugPrint('[RecentTrains] dropped $_legacyKey (untagged names)');
    }

    final raw = prefs?.getString(_key);
    if (raw == null || raw.isEmpty) return const [];
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! List) return const [];
      final out = <TrainSummary>[];
      for (final entry in decoded) {
        if (entry is! Map) continue;
        final m = entry.cast<String, dynamic>();
        final t = _fromMap(m);
        if (t == null) continue;
        out.add(t);
        _nameSources[t.number] = _sourceFromMap(m);
      }
      return out.take(maxEntries).toList();
    } catch (e) {
      // Corrupt/legacy payload: start clean rather than crash the home screen.
      debugPrint('[RecentTrains] could not read stored list: $e');
      return const [];
    }
  }

  /// Records a train as recently viewed. Re-viewing moves it to the front
  /// instead of duplicating it.
  ///
  /// [nameSource] describes where `train.name` came from. When an entry for this
  /// number already holds a better-sourced name, the incoming row is stored but
  /// keeps the name already known to be good: a RailKit name learned while
  /// tracking must not be undone by the next tap on a search row.
  void add(
    TrainSummary train, {
    TrainNameSource nameSource = TrainNameSource.unverified,
  }) {
    if (train.number.trim().isEmpty) return;

    final storedSource =
        _nameSources[train.number] ?? TrainNameSource.unverified;
    final previous = state.firstWhere(
      (t) => t.number == train.number,
      orElse: () => train,
    );

    var entry = train;
    var source = nameSource;
    if (storedSource.outranks(nameSource) && previous.name.trim().isNotEmpty) {
      entry = _withName(train, previous.name);
      source = storedSource;
    }

    final next = <TrainSummary>[
      entry,
      ...state.where((t) => t.number != entry.number),
    ].take(maxEntries).toList();
    _nameSources[entry.number] = source;
    state = next;
    _persist(next);
  }

  /// Replaces the stored name for [trainNumber] when [source] is at least as
  /// authoritative as what is already held.
  ///
  /// WRITE-BACK, NOT A FETCH. Called from the tracking controller once the route
  /// and live payloads have named the train — payloads the app fetches anyway for
  /// position and delay. That makes the correction free: no extra request, no
  /// quota, and it lands the first time the user opens a train whose stored name
  /// was the operator's abbreviation.
  ///
  /// Does nothing when the train is not in the list. A recent is created by
  /// opening a train, never by tracking one that was never recorded.
  void updateName(
    String trainNumber,
    String name, {
    required TrainNameSource source,
  }) {
    final number = trainNumber.trim();
    final trimmed = name.trim();
    if (number.isEmpty || trimmed.isEmpty) return;

    final index = state.indexWhere((t) => t.number == number);
    if (index == -1) return;

    final stored = _nameSources[number] ?? TrainNameSource.unverified;
    if (stored.outranks(source)) return;
    if (state[index].name == trimmed && stored == source) return;

    final next = [...state];
    next[index] = _withName(next[index], trimmed);
    _nameSources[number] = source;
    state = next;
    _persist(next);
    debugPrint('[RecentTrains] $number renamed to "$trimmed" (${source.name})');
  }

  void remove(String trainNumber) {
    final next = state.where((t) => t.number != trainNumber).toList();
    _nameSources.remove(trainNumber);
    state = next;
    _persist(next);
  }

  void clear() {
    state = const [];
    _nameSources.clear();
    _persist(const []);
  }

  Future<void> _persist(List<TrainSummary> list) async {
    final prefs = _prefs;
    if (prefs == null) {
      debugPrint('[RecentTrains] prefs unavailable — not persisted');
      return;
    }
    try {
      await prefs.setString(
        _key,
        jsonEncode(list.map(_toMap).toList()),
      );
    } catch (e) {
      debugPrint('[RecentTrains] persist failed: $e');
    }
  }

  /// Same row, different name. [TrainSummary] has no `copyWith`, and adding one
  /// for a single caller would put a storage concern in a view model.
  static TrainSummary _withName(TrainSummary t, String name) => TrainSummary(
        number: t.number,
        name: name,
        fromCode: t.fromCode,
        fromName: t.fromName,
        toCode: t.toCode,
        toName: t.toName,
        departure: t.departure,
        arrival: t.arrival,
        duration: t.duration,
        daysLabel: t.daysLabel,
        type: t.type,
        arrivalDayOffset: t.arrivalDayOffset,
        runningDaysMask: t.runningDaysMask,
        runsUntilLabel: t.runsUntilLabel,
      );

  /// Exposed for the write-back's caller and for tests; the map is private
  /// because nothing outside should be able to relabel a name's provenance.
  @visibleForTesting
  TrainNameSource sourceFor(String trainNumber) =>
      _nameSources[trainNumber] ?? TrainNameSource.unverified;

  static TrainNameSource _sourceFromMap(Map<String, dynamic> m) {
    final raw = m['nameSource']?.toString();
    return TrainNameSource.values.firstWhere(
      (s) => s.name == raw,
      // A v2 entry written before a future source is added, or a hand-edited
      // value: treat as unproven rather than guessing which provider it was.
      orElse: () => TrainNameSource.unverified,
    );
  }

  // ---------------------------------------------------------------------------
  // Serialisation. Kept local to this file: TrainSummary is a plain view model
  // and shouldn't grow storage concerns.
  // ---------------------------------------------------------------------------
  Map<String, dynamic> _toMap(TrainSummary t) => {
        'number': t.number,
        'name': t.name,
        'nameSource': sourceFor(t.number).name,
        'fromCode': t.fromCode,
        'fromName': t.fromName,
        'toCode': t.toCode,
        'toName': t.toName,
        'departure': t.departure,
        'arrival': t.arrival,
        'duration': t.duration,
        'daysLabel': t.daysLabel,
        'type': t.type,
        'arrivalDayOffset': t.arrivalDayOffset,
        'runningDaysMask': t.runningDaysMask,
        'runsUntilLabel': t.runsUntilLabel,
      };

  static TrainSummary? _fromMap(Map<String, dynamic> m) {
    final number = m['number']?.toString() ?? '';
    if (number.isEmpty) return null;
    String s(String key, [String fallback = '']) =>
        m[key]?.toString() ?? fallback;
    return TrainSummary(
      number: number,
      name: s('name', 'Train $number'),
      fromCode: s('fromCode'),
      fromName: s('fromName'),
      toCode: s('toCode'),
      toName: s('toName'),
      // Round-trip null as null. These used to come back as '--:--' or '' even
      // when the stored value was absent, which turned "unknown" into a value on
      // every restore from cache.
      departure: m['departure']?.toString(),
      arrival: m['arrival']?.toString(),
      duration: m['duration']?.toString(),
      daysLabel: m['daysLabel']?.toString(),
      type: s('type', 'Express'),
      arrivalDayOffset: (m['arrivalDayOffset'] as num?)?.toInt() ?? 0,
      runningDaysMask: m['runningDaysMask']?.toString(),
      runsUntilLabel: m['runsUntilLabel']?.toString(),
    );
  }
}
