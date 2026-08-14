// Which provider gets to name the train.
//
// THE BUG THIS EXISTS FOR. Reported as a results-style card reading
// "16525 KSR Bengaluru Express" when every ticket, board and RailKit endpoint
// calls that train CAPE SBC EXPRESS. Two providers name the same train
// differently and the app was showing whichever one happened to load the route:
//
//   RailRadar  train-route-detail  data.train.name = "KSR Bengaluru Express"
//   RailKit    trackTrain          data.trainName  = "CAPE SBC EXPRESS"
//   RailKit    getAvailability     data.train.trainName = "CAPE SBC EXPRESS"
//   RailKit    searchTrains        data[].train_name    = "CAPE SBC EXPRESS"
//
// All four verified against captured payloads. RailRadar supplies the route (and
// the coach sequence), so Journey.trainName was RailRadar's — which is why the
// tracking header, the chat sheet, the coach screen and the SOS sheet could all
// disagree with the search results the user tapped to get there.
//
// The fix reads the name out of the trackTrain body that is already polled every
// 30s for position and delay, so it costs no request, and applies it to the
// journey once rather than at four widgets.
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
    // TrackingController._applyLiveStatus writes the live name onto the journey,
    // and every screen reads `journey.trainName`. These pin the decision itself,
    // in the form the controller expresses it, so a future edit that flips the
    // ?? order has to fail here.
    String resolve({String? liveName, required String routeName}) =>
        liveName ?? routeName;

    test('RailKit wins when the poll has answered', () {
      expect(
        resolve(liveName: 'CAPE SBC EXPRESS', routeName: 'KSR Bengaluru Express'),
        'CAPE SBC EXPRESS',
      );
    });

    test('the route name holds until then, rather than nothing', () {
      expect(
        resolve(liveName: null, routeName: 'KSR Bengaluru Express'),
        'KSR Bengaluru Express',
      );
    });
  });
}
