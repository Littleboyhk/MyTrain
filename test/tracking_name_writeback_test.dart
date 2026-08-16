// The name write-back, end to end: RailRadar route in, RailKit status over the
// top, and the READABLE name out to both the journey and the stored recents
// entry.
//
// WHY THIS FILE EXISTS. The write-back is a few lines in
// `TrackingController._applyLiveStatus` and nothing but the compiler was checking
// that they run. The store's own behaviour is covered by
// `recent_trains_provenance_test.dart`; what was missing is proof that the
// controller ever calls it — a regression here would be silent, and the symptom
// (a home-screen card keeping a name the app has since improved on) is exactly
// what this was written to catch.
//
// THE EXPECTATIONS HERE WERE INVERTED ONCE, AND THAT IS THE POINT OF THIS NOTE.
// The first version asserted the opposite of what it asserts now: that RailKit's
// `CAPE SBC EXPRESS` overwrote RailRadar's `KSR Bengaluru Express`, because the
// abbreviation is the form printed on a ticket and shown on a platform board.
// That reading was reported as unreadable — the field is 16 characters and
// truncates mid-word — so the readable name now wins and the abbreviation is only
// a floor. Both rules were deliberate; the second one is current.
//
// The harness is deliberately minimal: two fake services, one fake connectivity
// state, real everything else. RailRadar supplies the route and therefore the
// name; RailKit's trackTrain supplies the operator's abbreviation. That is the
// real arrangement — the two providers genuinely disagree about 16525.
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:my_train/data/language_controller.dart'
    show sharedPreferencesProvider;
import 'package:my_train/data/offline/connectivity_service.dart';
import 'package:my_train/data/railkit_service.dart';
import 'package:my_train/data/railradar_service.dart';
import 'package:my_train/data/recent_trains_service.dart';
import 'package:my_train/data/remote_train_names.dart';
import 'package:my_train/data/tracking_controller.dart';
import 'package:my_train/data/train_name_catalog.dart';
import 'package:my_train/models/tracking_state.dart';
import 'package:my_train/models/train_summary.dart';
import 'package:shared_preferences/shared_preferences.dart';

const String kNumber = '16525';
const String kDate = '2026-08-15';

/// What RailRadar calls this train. Current, full, and what the app now shows.
const String kRouteName = 'KSR Bengaluru Express';

/// What RailKit calls it, in `trackTrain`, `getAvailability` and
/// `searchTrainBetweenStations` alike — the form on the ticket, and the form the
/// app now treats as a last resort.
const String kOperatorName = 'CAPE SBC EXPRESS';

// ---------------------------------------------------------------------------
// Fakes
// ---------------------------------------------------------------------------

class _FakeRailRadar extends RailRadarService {
  const _FakeRailRadar();

  @override
  bool get isAvailable => true;

  @override
  Future<RailRadarResponse> trainRouteDetail(String trainNumber) async =>
      RailRadarResponse(
        data: {
          'train': {
            'number': kNumber,
            'name': kRouteName,
            'type': 'Express',
            'source': {'code': 'CAPE', 'name': 'Kanniyakumari'},
            'destination': {'code': 'SBC', 'name': 'KSR Bengaluru'},
          },
          'route': [
            {
              'sequence': 1,
              'station': {'code': 'CAPE', 'name': 'Kanniyakumari'},
              'isHalt': true,
              'distance': 0,
              'departure': '14:15',
              'departureDay': 1,
            },
            {
              'sequence': 2,
              'station': {'code': 'BWT', 'name': 'Bangarapet'},
              'isHalt': true,
              'distance': 861,
              'arrival': '05:09',
              'arrivalDay': 2,
              'departure': '05:11',
              'departureDay': 2,
            },
            {
              'sequence': 3,
              'station': {'code': 'SBC', 'name': 'Ksr Bengaluru'},
              'isHalt': true,
              'distance': 932,
              'arrival': '07:00',
              'arrivalDay': 2,
            },
          ],
        },
        cached: false,
        usage: const RailRadarUsage(
          day: kDate,
          count: 1,
          limit: 50,
          warn: false,
        ),
      );
}

/// RailRadar unavailable, so the controller falls through to RailKit's
/// `getTrainInfo` for the route — the branch where the bundled catalog, not the
/// route provider, supplies the name.
class _FakeRailRadarDown extends RailRadarService {
  const _FakeRailRadarDown();

  @override
  bool get isAvailable => false;
}

class _FakeRailKit extends RailKitService {
  const _FakeRailKit({this.name = kOperatorName, this.scheduleOnly = false});

  /// The name the status payload carries. Null omits the field entirely, which is
  /// what a response without it looks like.
  final String? name;

  /// Mimics `track-train` answering `source: "schedule"` — a real route with no
  /// running status, which the controller treats as "no live fix".
  final bool scheduleOnly;

  @override
  bool get isAvailable => true;

  /// `getTrainInfo`, used only when RailRadar is down. Carries the operator's
  /// abbreviation, so whatever names the journey on this path came from the
  /// catalog rather than from here.
  @override
  Future<RailKitResponse> trainInfo(String trainNumber) async => RailKitResponse(
        data: {
          'trainInfo': {
            'train_no': trainNumber,
            'train_name': kOperatorName,
            'from_stn_code': 'CAPE',
            'to_stn_code': 'SBC',
          },
          'route': [
            {
              'stnCode': 'CAPE',
              'stnName': 'Kanniyakumari',
              'distance': '0',
              'departure': '14:15',
              'day': '1',
            },
            {
              'stnCode': 'BWT',
              'stnName': 'Bangarapet',
              'distance': '861',
              'arrival': '05:09',
              'departure': '05:11',
              'day': '2',
            },
            {
              'stnCode': 'SBC',
              'stnName': 'Ksr Bengaluru',
              'distance': '932',
              'arrival': '07:00',
              'day': '2',
            },
          ],
        },
        cached: false,
        usage: const RailKitUsage(count: 1, limit: 10000, warn: false),
        source: 'live',
      );

  @override
  Future<RailKitResponse> trackTrain({
    required String trainNumber,
    String? date,
  }) async =>
      RailKitResponse(
        data: {
          'trainNo': trainNumber,
          if (name != null) 'trainName': name,
          'date': '15-Aug-2026',
          'statusNote': 'Departed BANGARAPET(BWT) at 05:11 15-Aug (9 Min Late)',
          'currentStationCode': 'BWT',
          'timeline': [
            {
              'type': 'stoppage',
              'status': 'passed',
              'stationCode': 'BWT',
              'stationName': 'Bangarapet',
              'platform': '1',
              'arrival': {
                'scheduled': '05:09 15-Aug',
                'actual': '05:18 15-Aug',
                'delay': '9 Min',
              },
              'departure': {
                'scheduled': '05:11 15-Aug',
                'actual': '05:20 15-Aug',
                'delay': '9 Min',
              },
            },
          ],
        },
        cached: false,
        usage: const RailKitUsage(count: 1, limit: 10000, warn: false),
        source: scheduleOnly ? 'schedule' : 'live',
      );
}

/// Keeps the controller's connectivity listener off the platform channels.
class _OnlineConnectivity extends ConnectivityController {
  @override
  ConnectivityStatus build() => ConnectivityStatus.online;
}

// ---------------------------------------------------------------------------
// Harness
// ---------------------------------------------------------------------------

TrainSummary recent(String name) => TrainSummary(
      number: kNumber,
      name: name,
      fromCode: 'KYJ',
      fromName: 'Kayankulam Jn',
      toCode: 'SBC',
      toName: 'KSR Bengaluru',
      departure: '14:46',
      arrival: '07:00',
      duration: '16h 14m',
      type: 'Express',
    );

/// Boots a container with both providers faked, tracks [kNumber] to a settled
/// state, and returns the container so the test can inspect the recents store.
Future<ProviderContainer> track({
  RailKitService railkit = const _FakeRailKit(),
  RailRadarService railradar = const _FakeRailRadar(),
  TrainSummary? seedRecent,
  TrainNameSource seedSource = TrainNameSource.unverified,
}) async {
  SharedPreferences.setMockInitialValues({});
  final prefs = await SharedPreferences.getInstance();

  final c = ProviderContainer(
    overrides: [
      sharedPreferencesProvider.overrideWithValue(prefs),
      railKitServiceProvider.overrideWithValue(railkit),
      railRadarServiceProvider.overrideWithValue(railradar),
      connectivityProvider.overrideWith(_OnlineConnectivity.new),
    ],
  );
  addTearDown(c.dispose);

  if (seedRecent != null) {
    c.read(recentTrainsProvider.notifier).add(seedRecent, nameSource: seedSource);
  }

  // Hold a subscription so the family provider stays alive while it loads.
  const args = TrackingArgs(trainNumber: kNumber, date: kDate);
  final sub = c.listen(trackingProvider(args), (_, _) {});
  addTearDown(sub.close);

  // The controller kicks its load off in a microtask and then awaits two fake
  // services; a few event-loop turns settle it without any timer games.
  for (var i = 0; i < 12; i++) {
    await Future<void>.delayed(Duration.zero);
  }
  return c;
}

void main() {
  setUp(() {
    // The controller consults the catalog to tag provenance on the RailKit route
    // path. Empty rather than null so no test depends on the real asset, and so
    // 16525 resolves through RailRadar exactly as it does on a device.
    TrainNameCatalog.overrideForTest(const {});
    // Same for the tier above it: empty, so only the tests that seed a learned
    // name see one, and none of them can leak into the next.
    RemoteTrainNames.overrideForTest(const {});
  });
  tearDown(() {
    TrainNameCatalog.overrideForTest(null);
    RemoteTrainNames.overrideForTest(null);
  });

  test('the journey keeps the route provider name over RailKit\'s abbreviation',
      () async {
    // THE REVERSAL, ASSERTED. This test previously expected kOperatorName here.
    final c = await track();

    final state = c.read(trackingProvider(
      const TrackingArgs(trainNumber: kNumber, date: kDate),
    ));
    expect(state, isA<TrackingReady>(),
        reason: 'the harness did not reach a loaded state: $state');
    expect((state as TrackingReady).journey.trainName, kRouteName);
  });

  test('a stored recent is renamed to the readable name', () async {
    // THE REGRESSION GUARD. Seeded with the operator's abbreviation, which is
    // what a search row supplied before the catalog existed and what a pre-
    // reversal build wrote back. Tracking must upgrade the stored copy.
    final c = await track(
      seedRecent: recent(kOperatorName),
      seedSource: TrainNameSource.railkit,
    );

    final stored = c.read(recentTrainsProvider).single;
    expect(stored.name, kRouteName);
    expect(c.read(recentTrainsProvider.notifier).sourceFor(kNumber),
        TrainNameSource.railradar);
  });

  test('the rename does not disturb the rest of the stored entry', () async {
    final c = await track(seedRecent: recent(kOperatorName));

    final stored = c.read(recentTrainsProvider).single;
    expect(stored.fromCode, 'KYJ', reason: 'the searched leg must survive');
    expect(stored.toCode, 'SBC');
    expect(stored.departure, '14:46');
    expect(stored.duration, '16h 14m');
  });

  test('no recents entry is invented for a train that was never opened',
      () async {
    final c = await track();
    expect(c.read(recentTrainsProvider), isEmpty);
  });

  test('a status payload with no name leaves both the journey and the store',
      () async {
    // RailKit answering without the field changes nothing either way now: the
    // route provider's name was already the one being kept.
    final c = await track(
      railkit: const _FakeRailKit(name: null),
      seedRecent: recent(kRouteName),
    );

    final state = c.read(trackingProvider(
      const TrackingArgs(trainNumber: kNumber, date: kDate),
    )) as TrackingReady;
    expect(state.journey.trainName, kRouteName);
    expect(c.read(recentTrainsProvider).single.name, kRouteName);
  });

  test('a schedule-only response still records the route provider name',
      () async {
    // `source: "schedule"` means the route is real but there is no running
    // status, so no live status is mapped. Under the old rule that left nothing
    // to write back, because the name came from the status payload. It now comes
    // from the ROUTE, which loaded fine — so the store is still corrected, and a
    // train with no live fix is named just as well as one with.
    final c = await track(
      railkit: const _FakeRailKit(scheduleOnly: true),
      seedRecent: recent(kOperatorName),
      seedSource: TrainNameSource.railkit,
    );

    expect(c.read(recentTrainsProvider).single.name, kRouteName);
    expect(c.read(recentTrainsProvider.notifier).sourceFor(kNumber),
        TrainNameSource.railradar);
  });

  test('the catalog names a train whose route came from RailKit', () async {
    // The other route path: RailRadar unavailable, so `getTrainInfo` supplies the
    // route and the catalog supplies the name. Proves the tier below RailRadar is
    // wired, and that its provenance is recorded as `catalog` rather than
    // claiming a provider the app never called.
    TrainNameCatalog.overrideForTest(const {kNumber: 'Island Express'});

    final c = await track(railradar: const _FakeRailRadarDown());

    final state = c.read(trackingProvider(
      const TrackingArgs(trainNumber: kNumber, date: kDate),
    ));
    expect(state, isA<TrackingReady>(),
        reason: 'the harness did not reach a loaded state: $state');
    expect((state as TrackingReady).journey.trainName, 'Island Express');
  });

  test('a name learned from the shared table outranks the bundled asset on the '
      'RailKit path', () async {
    // Same path as above with both lower tiers holding a name, which is the case
    // the remote tier was added for: the asset's string is from 2016 and the
    // learned one is RailRadar's current name for a train someone has opened.
    //
    // THE TAG IS THE REAL ASSERTION. If this were recorded as `catalog` — or as
    // `railkit`, which is what it was before the tier existed — the ranking would
    // let the 2016 name overwrite the current one in storage on a later launch.
    TrainNameCatalog.overrideForTest(const {kNumber: 'Island Express'});
    RemoteTrainNames.overrideForTest(
      const {kNumber: 'Kanniyakumari - KSR Bengaluru Island Express'},
    );

    final c = await track(
      railradar: const _FakeRailRadarDown(),
      seedRecent: recent(kOperatorName),
      seedSource: TrainNameSource.railkit,
    );

    final state = c.read(trackingProvider(
      const TrackingArgs(trainNumber: kNumber, date: kDate),
    ));
    expect(state, isA<TrackingReady>(),
        reason: 'the harness did not reach a loaded state: $state');
    expect((state as TrackingReady).journey.trainName,
        'Kanniyakumari - KSR Bengaluru Island Express');
    expect(c.read(recentTrainsProvider).single.name,
        'Kanniyakumari - KSR Bengaluru Island Express');
    expect(c.read(recentTrainsProvider.notifier).sourceFor(kNumber),
        TrainNameSource.remote);
  });

  test('a live RailRadar fetch still outranks the learned name', () async {
    // The learned name is a cache of up to 90 days; the route payload here was
    // fetched this minute. The fresher one must win, and be tagged as such.
    RemoteTrainNames.overrideForTest(const {kNumber: 'A stale learned name'});

    final c = await track(
      seedRecent: recent(kOperatorName),
      seedSource: TrainNameSource.railkit,
    );

    expect(c.read(recentTrainsProvider).single.name, kRouteName);
    expect(c.read(recentTrainsProvider.notifier).sourceFor(kNumber),
        TrainNameSource.railradar);
  });
}
