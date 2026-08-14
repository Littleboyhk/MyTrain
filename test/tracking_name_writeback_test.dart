// The name write-back, end to end: RailRadar route in, RailKit status over the
// top, corrected name out to both the journey and the stored recents entry.
//
// WHY THIS FILE EXISTS. The write-back is three lines in
// `TrackingController._applyLiveStatus` and nothing but the compiler was checking
// that they run. The store's own behaviour is covered by
// `recent_trains_provenance_test.dart`; what was missing is proof that the
// controller ever calls it — a regression here would be silent, and the symptom
// (a home-screen card keeping a name the provider disagrees with) is exactly the
// bug this was written to fix.
//
// The harness is deliberately minimal: two fake services, one fake connectivity
// state, real everything else. RailRadar supplies the route and therefore the
// initial name; RailKit's trackTrain supplies the operator's name. That is the
// real arrangement — the two providers genuinely disagree about 16525.
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:my_train/data/language_controller.dart'
    show sharedPreferencesProvider;
import 'package:my_train/data/offline/connectivity_service.dart';
import 'package:my_train/data/railkit_service.dart';
import 'package:my_train/data/railradar_service.dart';
import 'package:my_train/data/recent_trains_service.dart';
import 'package:my_train/data/tracking_controller.dart';
import 'package:my_train/models/tracking_state.dart';
import 'package:my_train/models/train_summary.dart';
import 'package:shared_preferences/shared_preferences.dart';

const String kNumber = '16525';
const String kDate = '2026-08-15';

/// What RailRadar calls this train: its destination, not its route.
const String kRouteName = 'KSR Bengaluru Express';

/// What RailKit calls it, in `trackTrain`, `getAvailability` and
/// `searchTrainBetweenStations` alike — the form on the ticket.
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
  TrainSummary? seedRecent,
  TrainNameSource seedSource = TrainNameSource.unverified,
}) async {
  SharedPreferences.setMockInitialValues({});
  final prefs = await SharedPreferences.getInstance();

  final c = ProviderContainer(
    overrides: [
      sharedPreferencesProvider.overrideWithValue(prefs),
      railKitServiceProvider.overrideWithValue(railkit),
      railRadarServiceProvider.overrideWithValue(const _FakeRailRadar()),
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
  test('the journey takes RailKit name over the route provider name', () async {
    final c = await track();

    final state = c.read(trackingProvider(
      const TrackingArgs(trainNumber: kNumber, date: kDate),
    ));
    expect(state, isA<TrackingReady>(),
        reason: 'the harness did not reach a loaded state: $state');
    expect((state as TrackingReady).journey.trainName, kOperatorName);
  });

  test('a stored recent is renamed to the operator name', () async {
    // THE REGRESSION GUARD. Seeded exactly as the reported bug: the home card
    // holds RailRadar's name because that is what was current when the train was
    // opened. Tracking it must correct the stored copy.
    final c = await track(seedRecent: recent(kRouteName));

    final stored = c.read(recentTrainsProvider).single;
    expect(stored.name, kOperatorName);
    expect(c.read(recentTrainsProvider.notifier).sourceFor(kNumber),
        TrainNameSource.railkit);
  });

  test('the rename does not disturb the rest of the stored entry', () async {
    final c = await track(seedRecent: recent(kRouteName));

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
    // RailKit answering without the field must not blank anything: the route
    // provider's name is the honest fallback.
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

  test('a schedule-only response does not rename anything', () async {
    // `source: "schedule"` means the route is real but there is no running
    // status, so the controller maps no live status at all — and therefore has no
    // name to write back.
    final c = await track(
      railkit: const _FakeRailKit(scheduleOnly: true),
      seedRecent: recent(kRouteName),
    );

    expect(c.read(recentTrainsProvider).single.name, kRouteName);
    expect(c.read(recentTrainsProvider.notifier).sourceFor(kNumber),
        TrainNameSource.unverified);
  });
}
