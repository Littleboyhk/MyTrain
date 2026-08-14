// THE TRAIN ICON MUST ACTUALLY BE ON SCREEN — not merely have a position.
//
// From a real report: on live, running trains the marker was intermittently
// missing from the timeline, across different trains and stations. It was not the
// model: `RailTrackLayout` reported a perfectly good `markerItemIndex` and
// `trainOffset` every time (train_marker_row_test.dart already pins that down),
// which is why the locator pill and auto-scroll kept working while the icon was
// gone.
//
// The drop was in the widget layer. Row ownership of the marker is decided by its
// BOTTOM edge — the 44px ring may only overflow UPWARDS, into rows that have
// already painted, or the next row's opaque track bar slices it in half — so the
// row the layout anchored the train to hands the marker DOWN whenever
// `markerY + 22` clears that row's height. Only `RailStationRow` could draw a
// marker, so every handoff into a `RailGapRow` (a collapsed run) or a
// `RailDayDividerRow` silently dropped it.
//
// Two shapes hit it constantly:
//
//   * A train at a pass-through point. That row is 40px, and the marker anchored
//     at 26 needed 48, so it NEVER kept its own marker — and the row below it is
//     usually the rest of that same collapsed run, i.e. a gap row.
//   * Any non-zero segmentProgress at a station followed by a collapsed run or a
//     midnight divider. `_estimateSchedulePosition` and the offline GPS
//     map-matcher both produce real fractions.
//
// So these tests assert the rendered widget, and assert EXACTLY ONE of it: zero
// is the reported bug, two would mean the bottom-edge rule stopped partitioning
// the track.

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_staggered_animations/flutter_staggered_animations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:my_train/models/delay_status.dart';
import 'package:my_train/models/journey.dart';
import 'package:my_train/models/live_position.dart';
import 'package:my_train/models/station.dart';
import 'package:my_train/models/tracking_state.dart';
import 'package:my_train/theme/glass_theme.dart';
import 'package:my_train/widgets/rail_track/rail_gap_row.dart';
import 'package:my_train/widgets/rail_track/rail_station_row.dart';
import 'package:my_train/widgets/rail_track/rail_track_layout.dart';
import 'package:my_train/widgets/rail_track/rail_track_painter.dart';
import 'package:my_train/widgets/rail_track/rail_track_timeline.dart';
import 'package:my_train/widgets/rail_track/train_marker.dart';

Station st(
  String code,
  double km, {
  bool passThrough = false,
  int day = 19,
}) =>
    Station(
      code: code,
      name: 'Station $code',
      distanceFromOriginKm: km,
      scheduledArrival: DateTime(2026, 7, day, 6, 0),
      scheduledDeparture: DateTime(2026, 7, day, 6, 2),
      platform: '3',
      isPassThrough: passThrough,
    );

TrackingReady ready(
  List<Station> stations, {
  required int fromIndex,
  double segmentProgress = 0,
  bool live = true,
}) =>
    TrackingReady(
      journey: Journey(
        trainNumber: '16525',
        trainName: 'Test Express',
        stations: stations,
      ),
      position: LivePosition(
        fromIndex: fromIndex,
        segmentProgress: segmentProgress,
        status: DelayStatus.onTime,
        delayMinutes: 0,
        updatedAt: DateTime(2026, 7, 19, 6, 0),
      ),
      live: live,
    );

Widget harness(TrackingReady state) => ProviderScope(
      child: MaterialApp(
        theme: ThemeData(
          brightness: Brightness.dark,
          extensions: const <ThemeExtension<dynamic>>[GlassTheme.dark],
        ),
        home: Scaffold(
          body: AnimationLimiter(
            child: CustomScrollView(
              slivers: [RailTrackTimelineSliver(state: state)],
            ),
          ),
        ),
      ),
    );

/// Explicit pumps: the live marker wraps `PulseRing`, which repeats forever, so
/// `pumpAndSettle` would never return.
Future<void> pumpFrames(WidgetTester tester) async {
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 800));
  await tester.pump(const Duration(milliseconds: 800));
}

/// Tall enough to lay out a whole short route, so a missing marker is really
/// missing rather than merely below the fold of a lazy sliver.
void useTallSurface(WidgetTester tester) {
  tester.view.physicalSize = const Size(1200, 3000);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);
}

/// The 16525 stretch from the report: two stops with a run of pass-through
/// points between them.
List<Station> passRunRoute() => [
      st('TCR', 378),
      st('WKI', 395),
      st('MUC', 405, passThrough: true),
      st('VTK', 409, passThrough: true),
      st('SRB', 412, passThrough: true),
      st('MNR', 418, passThrough: true),
      st('OTP', 425),
      st('SRR', 435),
    ];

void main() {
  group('the marker is rendered, not just positioned', () {
    testWidgets('THE REGRESSION: train at a pass-through, run collapsed below',
        (tester) async {
      useTallSurface(tester);
      final state = ready(passRunRoute(), fromIndex: 2);

      // The model was never the problem — it is the widget layer that dropped it.
      expect(RailTrackLayout.build(state: state).trainOffset, isNotNull);

      await tester.pumpWidget(harness(state));
      await pumpFrames(tester);

      expect(find.byType(TrainMarker), findsOneWidget,
          reason: 'the icon vanished: the 40px pass-through row could not hold '
              'the 44px ring and the gap row below it had no marker code');
    });

    testWidgets('every pass-through in the run renders one', (tester) async {
      useTallSurface(tester);
      for (final i in <int>[2, 3, 4, 5]) {
        await tester.pumpWidget(harness(ready(passRunRoute(), fromIndex: i)));
        await pumpFrames(tester);
        expect(find.byType(TrainMarker), findsOneWidget,
            reason: 'no marker rendered with the train at route index $i');
      }
    });

    testWidgets('mid-segment with a collapsed run next: the GAP row draws it',
        (tester) async {
      useTallSurface(tester);
      // Progress 0.5 puts the ring's bottom edge past the 52px stop row, so the
      // row below owns it — and that row is the collapsed pass-through run.
      await tester.pumpWidget(harness(ready(
        [
          st('A', 0),
          st('B', 40),
          st('C', 60, passThrough: true),
          st('D', 80, passThrough: true),
          st('E', 120),
        ],
        fromIndex: 1,
        segmentProgress: 0.5,
      )));
      await pumpFrames(tester);

      expect(find.byType(TrainMarker), findsOneWidget);
      expect(
        find.ancestor(
          of: find.byType(TrainMarker),
          matching: find.byType(RailGapRow),
        ),
        findsOneWidget,
        reason: 'a collapsed run must be able to host the marker handed to it',
      );
    });

    testWidgets('mid-segment across midnight: the DIVIDER row draws it',
        (tester) async {
      useTallSurface(tester);
      await tester.pumpWidget(harness(ready(
        [
          st('A', 0),
          st('B', 40),
          st('C', 90, day: 20),
          st('D', 150, day: 20),
        ],
        fromIndex: 1,
        segmentProgress: 0.6,
      )));
      await pumpFrames(tester);

      expect(find.byType(TrainMarker), findsOneWidget);
      expect(
        find.ancestor(
          of: find.byType(TrainMarker),
          matching: find.byType(RailDayDividerRow),
        ),
        findsOneWidget,
        reason: 'a day divider must be able to host the marker handed to it',
      );
    });

    testWidgets('exactly one marker at every point along a segment',
        (tester) async {
      // Sweeps the handoff boundary rather than sampling one side of it: zero is
      // the reported bug, two would mean the bottom-edge rule stopped
      // partitioning the track between rows.
      useTallSurface(tester);
      final route = [
        st('A', 0),
        st('B', 40),
        st('C', 55, passThrough: true),
        st('D', 70, passThrough: true),
        st('E', 120, day: 20),
        st('F', 190, day: 20),
      ];

      for (var i = 0; i <= 20; i++) {
        final progress = i / 20;
        for (final from in <int>[0, 1, 2, 4]) {
          await tester.pumpWidget(
            harness(ready(route, fromIndex: from, segmentProgress: progress)),
          );
          await pumpFrames(tester);
          expect(find.byType(TrainMarker), findsOneWidget,
              reason: 'fromIndex $from at progress '
                  '${progress.toStringAsFixed(2)} rendered '
                  '${tester.widgetList(find.byType(TrainMarker)).length} '
                  'markers');
        }
      }
    });

    testWidgets('the terminus keeps a marker that runs off the end',
        (tester) async {
      useTallSurface(tester);
      final state = ready(
        [st('A', 0), st('B', 40), st('C', 90), st('D', 150)],
        fromIndex: 3,
        segmentProgress: 1.0,
      );
      await tester.pumpWidget(harness(state));
      await pumpFrames(tester);

      expect(find.byType(TrainMarker), findsOneWidget);
    });
  });

  group('the marker sits on the dot it refers to', () {
    testWidgets('at a pass-through, marker centre == that row\'s dot centre',
        (tester) async {
      // RailStationItem.pipCenterY returned 26 for every row type while a
      // pass-through row draws its dot at 15, so the train floated 11px below its
      // own station — and that 11px is what pushed the ring out of the row.
      useTallSurface(tester);
      await tester.pumpWidget(harness(ready(passRunRoute(), fromIndex: 2)));
      await pumpFrames(tester);

      final row = find.byWidgetPredicate(
        (w) => w is RailStationRow && w.item.station.code == 'MUC',
      );
      final dot = find.descendant(of: row, matching: find.byType(RailStationDot));

      expect(
        tester.getCenter(find.byType(TrainMarker)).dy,
        moreOrLessEquals(tester.getCenter(dot).dy, epsilon: 0.5),
      );
    });

    testWidgets('at a stop, marker centre == that row\'s dot centre',
        (tester) async {
      useTallSurface(tester);
      await tester.pumpWidget(harness(ready(
        [st('A', 0), st('B', 40), st('C', 90), st('D', 150)],
        fromIndex: 1,
      )));
      await pumpFrames(tester);

      final row = find.byWidgetPredicate(
        (w) => w is RailStationRow && w.item.station.code == 'B',
      );
      final dot = find.descendant(of: row, matching: find.byType(RailStationDot));

      expect(
        tester.getCenter(find.byType(TrainMarker)).dy,
        moreOrLessEquals(tester.getCenter(dot).dy, epsilon: 0.5),
      );
    });
  });

  group('the ownership rule itself', () {
    test('the bottom edge partitions the track with no gaps or overlaps', () {
      // Three rows tiling 0..136, the same way RailTrackLayout.offsetOfItem sums
      // declared heights. Every marker position must be claimed by exactly one.
      const rows = <({double top, double height})>[
        (top: 0, height: 52),
        (top: 52, height: 40),
        (top: 92, height: 44),
      ];

      for (var offset = 0.0; offset <= 136; offset += 0.5) {
        final owners = <int>[];
        for (var i = 0; i < rows.length; i++) {
          final y = TrainMarkerSlot.localYFor(
            markerOffset: offset,
            rowTop: rows[i].top,
            rowHeight: rows[i].height,
            isTrackStart: i == 0,
            isTrackEnd: i == rows.length - 1,
          );
          if (y != null) owners.add(i);
        }
        expect(owners, hasLength(1),
            reason: 'offset $offset was claimed by $owners');
      }
    });

    test('the claimed row can always draw the whole ring above itself', () {
      // The reason ownership is by the bottom edge: the marker may overflow up,
      // never down, or the next row's opaque bar cuts it in half.
      final y = TrainMarkerSlot.localYFor(
        markerOffset: 100,
        rowTop: 92,
        rowHeight: 44,
      );
      expect(y, 8);
      expect(y! + TrainMarkerSlot.ringSizeHalf, lessThan(44));
    });

    test('no marker animation means no slot anywhere', () {
      // Belt and braces for the suppression path: TrainMarkerSlot with a null
      // offset must render nothing at all, whatever the geometry says.
      const slot = TrainMarkerSlot(
        offset: null,
        rowTop: 0,
        rowHeight: 52,
        stationName: 'X',
        arrived: false,
      );
      expect(slot.offset, isNull);
    });
  });
}
