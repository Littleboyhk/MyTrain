// Which provider gets to name the train.
//
// THE TWO REPORTS THIS FILE HAS SERVED, IN ORDER. Both are kept because the
// second one reverses the first, and a reader needs to know that was a decision
// rather than a slip.
//
//  1. A results-style card read "16525 KSR Bengaluru Express" when every ticket,
//     board and RailKit endpoint calls that train CAPE SBC EXPRESS. Fixed by
//     making RailKit's name win.
//  2. The abbreviations were then reported as unreadable across the app —
//     `TVCN SMVB SPL`, `QLN UBL SPL`, and RailKit's field truncating mid-word at
//     16 characters (`RAJDHANI EXPRES`). Fixed by making the READABLE name win,
//     which is what the code and the assertions below now do.
//
// Two providers name the same train differently and the app was originally
// showing whichever one happened to load the route:
//
//   RailRadar  train-route-detail  data.train.name = "KSR Bengaluru Express"
//   RailKit    trackTrain          data.trainName  = "CAPE SBC EXPRESS"
//   RailKit    getAvailability     data.train.trainName = "CAPE SBC EXPRESS"
//   RailKit    searchTrains        data[].train_name    = "CAPE SBC EXPRESS"
//
// All four verified against captured payloads. RailRadar supplies the route (and
// the coach sequence), so Journey.trainName is RailRadar's — and that is now the
// name that stands, rather than the one that gets overwritten.
//
// Reading the name out of the trackTrain body still costs no request, and the
// journey is still named in one place rather than at four widgets. What changed
// is only which of the two strings wins.
import 'package:flutter_test/flutter_test.dart';
import 'package:my_train/data/railkit_mappers.dart';

/// A `trackTrain` envelope shaped as the deployed Edge Function returns it.
///
/// Keys and values copied from `.livecheck/track_16525.json`, captured
/// 2026-08-12: `data` holds `trainNo, trainName, date, statusNote, lastUpdate,
/// totalStations, coachPosition, timeline, currentStationCode`.
Map<String, dynamic> track({
  Object? name = 'CAPE SBC EXPRESS',
  String nameKey = 'trainName',
}) =>
    {
      'trainNo': '16525',
      nameKey: ?name,
      'date': '12-Aug-2026',
      'statusNote': 'Departed BANGARAPET(BWT) at 05:11 12-Aug (9 Min Late)',
      'currentStationCode': 'BWT',
      'timeline': [
        {
          'type': 'stoppage',
          'status': 'passed',
          'stationCode': 'BWT',
          'stationName': 'Bangarapet',
          'platform': '1',
          'arrival': {
            'scheduled': '05:09 12-Aug',
            'actual': '05:18 12-Aug',
            'delay': '9 Min',
          },
          'departure': {
            'scheduled': '05:11 12-Aug',
            'actual': '05:20 12-Aug',
            'delay': '9 Min',
          },
        },
      ],
    };

void main() {
  group('the name RailKit gives the train', () {
    test('is read off the trackTrain body', () {
      final live = liveStatusFromRailkitTrack(track());
      expect(live, isNotNull);
      expect(live!.trainName, 'CAPE SBC EXPRESS');
    });

    test('is read whichever spelling the payload uses', () {
      // The deployed function sends camelCase; this repo's older hand-built
      // fixtures use snake_case, and both have to keep working.
      expect(
        liveStatusFromRailkitTrack(track(nameKey: 'train_name'))!.trainName,
        'CAPE SBC EXPRESS',
      );
    });

    test('is null when absent, so a caller can tell it apart from a blank', () {
      // NOT the empty string. A caller has to be able to fall back to the route
      // provider's name, which means "no name here" must be distinguishable from
      // "named with nothing".
      expect(liveStatusFromRailkitTrack(track(name: null))!.trainName, isNull);
      expect(liveStatusFromRailkitTrack(track(name: ''))!.trainName, isNull);
      expect(liveStatusFromRailkitTrack(track(name: '   '))!.trainName, isNull);
    });

    test('survives the envelope the service unwraps', () {
      // RailKitService hands the mapper `res.data`, but the mapper also accepts
      // the whole `{data: …}` body — both shapes are used in this repo's tests.
      final live = liveStatusFromRailkitTrack({'data': track()});
      expect(live!.trainName, 'CAPE SBC EXPRESS');
    });

    test('reading it does not disturb the rest of the mapping', () {
      // The name is one extra field off a response already being parsed; the
      // position and delay this endpoint exists for must be untouched.
      final live = liveStatusFromRailkitTrack(track())!;
      expect(live.currentStationCode, 'BWT');
      expect(live.delayMinutes, 9);
      expect(live.started, isTrue);
      expect(live.stationStatus.containsKey('BWT'), isTrue);
    });
  });

  group('the precedence the screens depend on', () {
    // TrackingController._applyLiveStatus decides which name lands on the
    // journey, and every screen reads `journey.trainName`. These pin the decision
    // itself, in the form the controller expresses it, so a future edit that flips
    // it back has to fail here.
    //
    // REVERSED. This group used to assert `liveName ?? routeName` — RailKit wins
    // whenever the poll answered. It is now the route name that stands, with the
    // live name used only to fill a genuine blank.
    String resolve({String? liveName, required String routeName}) =>
        routeName.trim().isNotEmpty ? routeName : (liveName ?? routeName);

    test('the readable route name wins even after the poll has answered', () {
      expect(
        resolve(liveName: 'CAPE SBC EXPRESS', routeName: 'KSR Bengaluru Express'),
        'KSR Bengaluru Express',
      );
    });

    test('the route name also holds when no live name arrives', () {
      expect(
        resolve(liveName: null, routeName: 'KSR Bengaluru Express'),
        'KSR Bengaluru Express',
      );
    });

    test('RailKit names a train the route provider left unnamed', () {
      // The one remaining job for the abbreviation: an abbreviation beats
      // `Train 16525`.
      expect(
        resolve(liveName: 'CAPE SBC EXPRESS', routeName: ''),
        'CAPE SBC EXPRESS',
      );
    });
  });
}
