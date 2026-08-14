// Per-station timing from RailKit's `trackTrain` timeline.
//
// FIXTURES ARE REAL PAYLOAD, NOT INVENTED. Both were captured from the deployed
// `track-train` Edge Function for train 12951 on 2026-08-12 at ~04:50 IST, one per
// date, and both came back `source: "live"`:
//
//   date 2026-08-11 (mid-journey)   statuses: passed, current, upcoming
//     MMCT passed   dep{scheduled "17:00 11-Aug", actual "17:01 11-Aug", delay "1 Min"}
//     BVI  passed   arr{scheduled "17:20 11-Aug", actual "--",            delay ""}
//     ST   passed   arr{scheduled "19:43 11-Aug", actual "19:52 11-Aug",  delay "9 Min"}
//
//   date 2026-08-12 (yet to depart) statuses: current, upcoming
//     MMCT current  dep{scheduled "17:00 12-Aug", actual "17:00 12-Aug*", delay "On Time"}
//     BVI  upcoming arr{scheduled "17:20 12-Aug", actual "17:20 12-Aug*", delay "On Time"}
//
// THE BUG THESE EXIST FOR. `_clockOnto` matched `RegExp(r'^(\d{1,2}):(\d{2})$')`,
// anchored at both ends, so every one of those strings parsed as null â€” the day
// suffix is always present. That silently disabled the whole feature: no observed
// actual anywhere, so no green and no red on any station, no computed
// `delayMinutes`, and the midnight day-offset counter never advanced. Nothing
// failed loudly, which is why it survived; the widget simply had nothing to show.
//
// AND THE TRAP THE FIX WALKS INTO. Once the times parse, the 2026-08-12 payload
// hands us a `current` origin whose actual is the scheduled time with a `*` and
// "On Time" â€” hours before the train departs. Stage alone would call that
// observed, so it would render GREEN on a train sitting in the platform. The star
// is therefore parsed as an estimate flag rather than stripped, and refused.
import 'package:flutter_test/flutter_test.dart';
import 'package:my_train/data/railkit_mappers.dart';
import 'package:my_train/models/station_live_status.dart';

/// A `trackTrain` envelope carrying [stops], shaped exactly as the Edge Function
/// returns it.
Map<String, dynamic> payload(List<Map<String, dynamic>> stops,
        {String date = ''}) =>
    {
      'train_number': '12951',
      'train_name': 'MUMBAI RAJDHANI',
      if (date.isNotEmpty) 'date': date,
      'status': 'Running',
      'timeline': stops,
    };

Map<String, dynamic> stop({
  required String code,
  required String status,
  String? arrScheduled,
  String? arrActual,
  String arrDelay = '',
  String? depScheduled,
  String? depActual,
  String depDelay = '',
}) =>
    {
      'type': 'stoppage',
      'status': status,
      'stationCode': code,
      'stationName': 'Station $code',
      'platform': '1',
      'arrival': {
        'scheduled': arrScheduled ?? '--',
        'actual': arrActual ?? '--',
        'delay': arrDelay,
      },
      'departure': {
        'scheduled': depScheduled ?? '--',
        'actual': depActual ?? '--',
        'delay': depDelay,
      },
    };

void main() {
  group('the 2026-08-11 payload â€” train mid-journey', () {
    late Map<String, StationLiveStatus> byCode;

    setUp(() {
      final live = liveStatusFromRailkitTrack(payload(
        date: '11-Aug-2026',
        [
          stop(
            code: 'MMCT',
            status: 'passed',
            arrScheduled: 'SRC',
            arrActual: 'SRC',
            depScheduled: '17:00 11-Aug',
            depActual: '17:01 11-Aug',
            depDelay: '1 Min',
          ),
          stop(
            code: 'BVI',
            status: 'passed',
            arrScheduled: '17:20 11-Aug',
            arrActual: '--',
            depScheduled: '17:22 11-Aug',
            depActual: '--',
          ),
          stop(
            code: 'ST',
            status: 'passed',
            arrScheduled: '19:43 11-Aug',
            arrActual: '19:52 11-Aug',
            arrDelay: '9 Min',
            depScheduled: '19:48 11-Aug',
            depActual: '19:58 11-Aug',
            depDelay: '10 Min',
          ),
          stop(
            code: 'NDLS',
            status: 'upcoming',
            arrScheduled: '08:32 12-Aug',
            arrActual: '08:32 12-Aug*',
            arrDelay: 'On Time',
          ),
        ],
      ));
      expect(live, isNotNull, reason: 'the real payload must map at all');
      byCode = live!.stationStatus;
    });

    test('times with a day suffix parse â€” the bug that disabled everything', () {
      final dep = byCode['MMCT']!.departure;
      expect(dep.hasScheduled, isTrue,
          reason: '"17:00 11-Aug" must parse; the old regex rejected it');
      expect(dep.hasActual, isTrue);
      expect(dep.scheduled!.hour, 17);
      expect(dep.scheduled!.minute, 0);
      expect(dep.actual!.minute, 1);
    });

    test('a one-minute departure is on time, not late', () {
      final dep = byCode['MMCT']!.departure;
      expect(dep.delayMinutes, 1);
      expect(verdictFor(dep, actualObserved: true), TimingVerdict.onTime);
    });

    test('nine minutes late is red, and computed rather than read off the label',
        () {
      final arr = byCode['ST']!.arrival;
      expect(arr.delayMinutes, 9);
      expect(arr.delayMinutesFromLabel, 9, reason: 'label agrees with the clocks');
      expect(verdictFor(arr, actualObserved: true), TimingVerdict.delayed);
    });

    test('a passed station with "--" for an actual stays neutral', () {
      // Real case: BVI on this date. Passed, so the stage permits an actual, and
      // there simply is not one. Must not fall back to calling it on time.
      final arr = byCode['BVI']!.arrival;
      expect(arr.hasActual, isFalse);
      expect(arr.hasObservedActual, isFalse);
      expect(verdictFor(arr, actualObserved: true), TimingVerdict.unknown);
    });

    test('the observed delay reaches the train-level figure', () {
      final live = liveStatusFromRailkitTrack(payload(date: '11-Aug-2026', [
        stop(
          code: 'ST',
          status: 'passed',
          arrScheduled: '19:43 11-Aug',
          arrActual: '19:52 11-Aug',
          arrDelay: '9 Min',
        ),
      ]));
      expect(live!.delayMinutes, 9,
          reason: 'the label digits drive the hero card and the projections');
    });
  });

  group('the 2026-08-12 payload â€” train yet to depart', () {
    late Map<String, StationLiveStatus> byCode;

    setUp(() {
      final live = liveStatusFromRailkitTrack(payload(
        date: '12-Aug-2026',
        [
          stop(
            code: 'MMCT',
            status: 'current',
            arrScheduled: 'SRC',
            arrActual: 'SRC',
            depScheduled: '17:00 12-Aug',
            depActual: '17:00 12-Aug*',
            depDelay: 'On Time',
          ),
          stop(
            code: 'BVI',
            status: 'upcoming',
            arrScheduled: '17:20 12-Aug',
            arrActual: '17:20 12-Aug*',
            arrDelay: 'On Time',
            depScheduled: '17:22 12-Aug',
            depActual: '17:22 12-Aug*',
            depDelay: 'On Time',
          ),
        ],
      ));
      byCode = live!.stationStatus;
    });

    test('the star is kept as an estimate flag, not stripped and forgotten', () {
      final dep = byCode['MMCT']!.departure;
      expect(dep.hasActual, isTrue, reason: 'the clock itself still parses');
      expect(dep.actualIsEstimated, isTrue);
      expect(dep.hasObservedActual, isFalse);
    });

    test('a starred echo on a CURRENT station earns no verdict', () {
      // The trap: stage says the train is here, the clocks agree exactly, and the
      // label says "On Time" â€” every signal points at green, on a train that has
      // not left the platform.
      final dep = byCode['MMCT']!.departure;
      expect(dep.delayMinutes, 0);
      expect(dep.delayMinutesFromLabel, 0);
      expect(verdictFor(dep, actualObserved: true), TimingVerdict.unknown,
          reason: 'an estimate must not be coloured, however confident it looks');
    });

    test('upcoming stations are refused on stage as well as on the star', () {
      final arr = byCode['BVI']!.arrival;
      expect(byCode['BVI']!.canShowActual, isFalse);
      expect(verdictFor(arr, actualObserved: false), TimingVerdict.unknown);
    });

    test('an unstarred actual on the same shape still counts', () {
      // Guards the flag against being hardcoded true for this payload shape.
      final live = liveStatusFromRailkitTrack(payload(date: '12-Aug-2026', [
        stop(
          code: 'MMCT',
          status: 'current',
          depScheduled: '17:00 12-Aug',
          depActual: '17:06 12-Aug',
          depDelay: '6 Min',
        ),
      ]));
      final dep = live!.stationStatus['MMCT']!.departure;
      expect(dep.actualIsEstimated, isFalse);
      expect(dep.hasObservedActual, isTrue);
      expect(verdictFor(dep, actualObserved: true), TimingVerdict.delayed);
    });
  });

  group('the formats that must keep yielding nothing', () {
    test('SRC and DSTN are sentinels, not times', () {
      final live = liveStatusFromRailkitTrack(payload([
        stop(
          code: 'MMCT',
          status: 'passed',
          arrScheduled: 'SRC',
          arrActual: 'SRC',
          depScheduled: '17:00 11-Aug',
          depActual: '17:01 11-Aug',
        ),
      ]));
      final arr = live!.stationStatus['MMCT']!.arrival;
      expect(arr.hasScheduled, isFalse);
      expect(arr.isTerminusSentinel, isTrue);
    });

    test('a bare clock with no suffix still parses', () {
      // RailKit's published sample shows this shape; both must work.
      final live = liveStatusFromRailkitTrack(payload([
        stop(
          code: 'ST',
          status: 'passed',
          arrScheduled: '19:43',
          arrActual: '19:52',
          arrDelay: '9 Min',
        ),
      ]));
      final arr = live!.stationStatus['ST']!.arrival;
      expect(arr.delayMinutes, 9);
    });

    test('junk that merely contains a clock is still refused', () {
      final live = liveStatusFromRailkitTrack(payload([
        stop(
          code: 'ST',
          status: 'passed',
          arrScheduled: 'delayed until 19:43 somewhere',
          arrActual: '19:52 11-Aug-2026 extra',
        ),
      ]));
      final arr = live!.stationStatus['ST']!.arrival;
      expect(arr.hasScheduled, isFalse,
          reason: 'the pattern is anchored â€” a clock inside prose is not a time');
      expect(arr.hasActual, isFalse);
    });
  });
}

