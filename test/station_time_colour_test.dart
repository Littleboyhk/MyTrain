// The colour of a station's time text on the live timeline.
//
// WHY A WIDGET TEST AND NOT JUST THE MODEL. railkit_station_timing_test.dart
// proves the verdicts; this proves they reach the screen. The two failure modes it
// guards are both invisible to a model test: a row that never renders the actual
// line at all (which is what the `_clockOnto` regex bug produced — every verdict
// was correct and nothing was drawn), and a row that draws it in the wrong colour.
//
// FIXTURE VALUES ARE THE REAL ONES, from the deployed track-train function for
// 12951 (see the header of railkit_station_timing_test.dart):
//   MMCT  passed   dep 17:00 -> 17:01          "1 Min"    => on time, GREEN
//   ST    passed   arr 19:43 -> 19:52          "9 Min"    => late,    RED
//   BVI   passed   arr 17:20 -> "--"           ""         => nothing
//   MMCT  current  dep 17:00 -> "17:00*"       "On Time"  => nothing (estimate)
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_staggered_animations/flutter_staggered_animations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:my_train/models/delay_status.dart';
import 'package:my_train/models/journey.dart';
import 'package:my_train/models/live_position.dart';
import 'package:my_train/models/station.dart';
import 'package:my_train/models/station_live_status.dart';
import 'package:my_train/models/tracking_state.dart';
import 'package:my_train/theme/app_colors.dart';
import 'package:my_train/theme/glass_theme.dart';
import 'package:my_train/widgets/rail_track/rail_track_timeline.dart';

/// Journey day, so scheduled and actual land on the same date.
final _day = DateTime(2026, 8, 11);

DateTime _at(int h, int m) => DateTime(_day.year, _day.month, _day.day, h, m);

Station _station(
  String code,
  double km, {
  DateTime? arr,
  DateTime? dep,
  StationLiveStatus? live,
}) {
  final s = Station(
    code: code,
    name: 'Station $code',
    distanceFromOriginKm: km,
    scheduledArrival: arr,
    scheduledDeparture: dep,
    platform: '1',
  );
  return live == null ? s : s.withLive(live);
}

Widget _harness(List<Station> stations) {
  return ProviderScope(
    child: MaterialApp(
      theme: ThemeData(
        brightness: Brightness.dark,
        extensions: const <ThemeExtension<dynamic>>[GlassTheme.dark],
      ),
      home: Scaffold(
        body: AnimationLimiter(
          child: CustomScrollView(
            slivers: [
              RailTrackTimelineSliver(
                state: TrackingReady(
                  journey: Journey(
                    trainNumber: '12951',
                    trainName: 'Mumbai Rajdhani',
                    stations: stations,
                  ),
                  position: LivePosition(
                    fromIndex: 1,
                    segmentProgress: 0,
                    status: DelayStatus.delayed,
                    delayMinutes: 0,
                    updatedAt: _at(20, 0),
                  ),
                  live: true,
                ),
              ),
            ],
          ),
        ),
      ),
    ),
  );
}

Future<void> _pump(WidgetTester tester) async {
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 800));
  await tester.pump(const Duration(milliseconds: 800));
}

/// Colour of the first Text whose data is exactly [text].
Color? _colourOf(WidgetTester tester, String text) {
  final f = find.text(text);
  if (f.evaluate().isEmpty) return null;
  return tester.widget<Text>(f.first).style?.color;
}

void main() {
  // Wide and tall: the fixed time columns must not overflow, and every row has to
  // be laid out to be found.
  void useSurface(WidgetTester tester) {
    tester.view.physicalSize = const Size(520, 2000);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
  }

  testWidgets('an observed on-time actual renders green', (tester) async {
    useSurface(tester);
    await tester.pumpWidget(_harness([
      _station('MMCT', 0,
          dep: _at(17, 0),
          live: StationLiveStatus(
            stationCode: 'MMCT',
            stage: StationLiveStage.passed,
            departure: StationLegStatus(
              scheduled: _at(17, 0),
              actual: _at(17, 1),
              rawDelay: '1 Min',
            ),
          )),
      _station('ST', 262, arr: _at(19, 43), dep: _at(19, 48)),
      _station('NDLS', 1385, arr: _at(8, 32)),
    ]));
    await _pump(tester);

    expect(_colourOf(tester, '5:01 PM'), AppColors.onTime,
        reason: 'one minute late is within the 5-minute threshold');
  });

  testWidgets('an observed late actual renders red', (tester) async {
    useSurface(tester);
    await tester.pumpWidget(_harness([
      _station('MMCT', 0, dep: _at(17, 0)),
      _station('ST', 262,
          arr: _at(19, 43),
          dep: _at(19, 48),
          live: StationLiveStatus(
            stationCode: 'ST',
            stage: StationLiveStage.passed,
            arrival: StationLegStatus(
              scheduled: _at(19, 43),
              actual: _at(19, 52),
              rawDelay: '9 Min',
            ),
          )),
      _station('NDLS', 1385, arr: _at(8, 32)),
    ]));
    await _pump(tester);

    expect(_colourOf(tester, '7:52 PM'), AppColors.delayed);
  });

  testWidgets('a starred estimate on a current station renders nothing',
      (tester) async {
    // The trap the star exists for: stage, clocks and label all say "on time" on
    // a train that has not departed.
    useSurface(tester);
    await tester.pumpWidget(_harness([
      _station('MMCT', 0,
          dep: _at(17, 0),
          live: StationLiveStatus(
            stationCode: 'MMCT',
            stage: StationLiveStage.current,
            departure: StationLegStatus(
              scheduled: _at(17, 0),
              actual: _at(17, 0),
              actualIsEstimated: true,
              rawDelay: 'On Time',
            ),
          )),
      _station('ST', 262, arr: _at(19, 43)),
      _station('NDLS', 1385, arr: _at(8, 32)),
    ]));
    await _pump(tester);

    // The scheduled time is drawn once, in the default colour. An actual line
    // would add a SECOND '5:00 PM' in green.
    expect(find.text('5:00 PM'), findsOneWidget);
    expect(_colourOf(tester, '5:00 PM'), isNot(AppColors.onTime));
  });

  testWidgets('a passed station whose actual is "--" renders nothing',
      (tester) async {
    useSurface(tester);
    await tester.pumpWidget(_harness([
      _station('MMCT', 0, dep: _at(17, 0)),
      _station('BVI', 30,
          arr: _at(17, 20),
          dep: _at(17, 22),
          live: StationLiveStatus(
            stationCode: 'BVI',
            stage: StationLiveStage.passed,
            // Exactly what RailKit sent: passed, and no actual at all.
            arrival: StationLegStatus(scheduled: _at(17, 20)),
          )),
      _station('NDLS', 1385, arr: _at(8, 32)),
    ]));
    await _pump(tester);

    expect(find.text('5:20 PM'), findsOneWidget);
    expect(_colourOf(tester, '5:20 PM'), isNot(AppColors.onTime));
    expect(_colourOf(tester, '5:20 PM'), isNot(AppColors.delayed));
  });
}
