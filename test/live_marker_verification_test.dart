// LIVE-DATA VERIFICATION for the train marker, not a fixture sweep.
//
// The fixture tests (train_marker_visible_test.dart) assert the geometry rule.
// This file asserts the same thing against REAL payloads captured from the
// deployed backend — RailRadar `train-route-detail` for the rendered route and
// RailKit `trackTrain` (via the `track-train` Edge Function) for the live
// position — and runs them through the SAME mappers the tracking controller uses:
//
//     journeyFromRailRadarRoute(route['data'])      → the route, pass-throughs and all
//     liveStatusFromRailkitTrack(track['data'])     → currentStationCode, delay, started
//     PositionResolution.resolve(stations, code)    → fromIndex, live, source
//
// WHY THIS EXISTS: fixtures encode what we believe the feed looks like. A route
// whose pass-through pattern, station-code join and `status` values come from the
// real feed can behave differently, and this project has already been bitten by
// exactly that (a time-parsing regex that fixtures were happy with).
//
// The payloads live in `.livecheck/`, captured 2026-08-13 ~04:30 IST:
//   * 16525 CAPE SBC EXPRESS — the train from the original report. At capture it
//     was at MULANUR (MAR), a `type: intermediate` entry, i.e. sitting on a
//     pass-through with the rest of its run collapsed below: the exact shape that
//     rendered no marker.
//   * 12601 MAS MAQ SF MAIL — at PODANUR JN (PTJ) on the Coimbatore stretch,
//     47 minutes late: a stoppage anchor with a real delay, as the control.
//
// The test SKIPS rather than fails when the captures are absent, so a clone
// without them still runs green.

import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_staggered_animations/flutter_staggered_animations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:my_train/data/railkit_mappers.dart';
import 'package:my_train/data/railradar_mappers.dart';
import 'package:my_train/data/tracking_controller.dart';
import 'package:my_train/models/delay_status.dart';
import 'package:my_train/models/journey.dart';
import 'package:my_train/models/live_position.dart';
import 'package:my_train/models/station.dart';
import 'package:my_train/models/tracking_state.dart';
import 'package:my_train/theme/glass_theme.dart';
import 'package:my_train/widgets/rail_track/rail_gap_row.dart';
import 'package:my_train/widgets/rail_track/rail_station_row.dart';
import 'package:my_train/widgets/rail_track/rail_track_layout.dart';
import 'package:my_train/widgets/rail_track/rail_track_timeline.dart';
import 'package:my_train/widgets/rail_track/train_marker.dart';

const Key kShotKey = Key('live-marker-shot');

const String _dir = '.livecheck';

Map<String, dynamic>? _load(String name) {
  final f = File('$_dir/$name');
  if (!f.existsSync()) return null;
  return jsonDecode(f.readAsStringSync()) as Map<String, dynamic>;
}

/// Route + live status through the real mappers, composed the way
/// `TrackingController._applyLiveStatus` composes them.
({Journey journey, RailkitLiveStatus live, PositionResolution res})? _real(
  String trainNumber,
) {
  final route = _load('route_$trainNumber.json');
  final track = _load('track_${trainNumber}_y.json');
  if (route == null || track == null) return null;

  final journey = journeyFromRailRadarRoute(route['data']);
  if (journey == null) return null;

  final live = liveStatusFromRailkitTrack(track['data']);
  if (live == null) return null;
  final res = PositionResolution.resolve(journey.stations, live.currentStationCode);
  return (journey: journey, live: live, res: res);
}

TrackingReady _ready({
  required Journey journey,
  required int fromIndex,
  required double progress,
  required int delayMinutes,
  required bool live,
}) =>
    TrackingReady(
      journey: journey,
      position: LivePosition(
        fromIndex: fromIndex,
        segmentProgress: progress,
        status: delayMinutes > 0 ? DelayStatus.delayed : DelayStatus.onTime,
        delayMinutes: delayMinutes,
        updatedAt: DateTime.now(),
      ),
      live: live,
    );

Widget harness(TrackingReady state, {ScrollController? controller}) =>
    ProviderScope(
      child: MaterialApp(
        theme: ThemeData(
          brightness: Brightness.dark,
          extensions: const <ThemeExtension<dynamic>>[GlassTheme.dark],
        ),
        home: Scaffold(
          backgroundColor: const Color(0xFF07070C),
          body: RepaintBoundary(
            key: kShotKey,
            child: AnimationLimiter(
              child: CustomScrollView(
                controller: controller,
                slivers: [RailTrackTimelineSliver(state: state)],
              ),
            ),
          ),
        ),
      ),
    );

Future<void> pumpFrames(WidgetTester tester) async {
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 800));
  await tester.pump(const Duration(milliseconds: 800));
}

void useTallSurface(WidgetTester tester, {Size size = const Size(1100, 2400)}) {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);
}

/// Writes a PNG of the rendered timeline so the result can be eyeballed rather
/// than only asserted. Must run inside [WidgetTester.runAsync]: rasterising is a
/// real async operation and never completes on the fake test clock.
Future<void> shoot(WidgetTester tester, String name) async {
  await tester.runAsync(() async {
    final boundary =
        tester.renderObject<RenderRepaintBoundary>(find.byKey(kShotKey));
    final ui.Image image = await boundary.toImage(pixelRatio: 1.0);
    final data = await image.toByteData(format: ui.ImageByteFormat.png);
    image.dispose();
    Directory(_dir).createSync(recursive: true);
    File('$_dir/$name.png').writeAsBytesSync(data!.buffer.asUint8List());
  });
}

/// Which row type is drawing the marker — the whole question this bug turned on.
String markerOwner(WidgetTester tester) {
  if (find.byType(TrainMarker).evaluate().isEmpty) return 'NOTHING (marker lost)';
  for (final entry in <(String, Type)>[
    ('RailStationRow', RailStationRow),
    ('RailGapRow', RailGapRow),
    ('RailDayDividerRow', RailDayDividerRow),
  ]) {
    final f = find.ancestor(
      of: find.byType(TrainMarker),
      matching: find.byType(entry.$2),
    );
    if (f.evaluate().isNotEmpty) {
      if (entry.$2 == RailStationRow) {
        final row = tester.widget<RailStationRow>(f.first);
        return 'RailStationRow(${row.item.station.code}'
            '${row.item.station.isPassThrough ? ',pass-through' : ',stop'})';
      }
      return entry.$1;
    }
  }
  return 'unknown ancestor';
}

void main() {
  final live16525 = _real('16525');
  final live12601 = _real('12601');

  group('16525 — the reported train, real payloads', () {
    testWidgets('the captured feed really is the failing shape', (tester) async {
      final d = live16525!;
      final code = d.live.currentStationCode;
      final i = d.res.index;
      final passThrough =
          d.journey.stations.where((s) => s.isPassThrough).length;

      debugPrint('[live] 16525 ${d.journey.trainName}: '
          '${d.journey.stations.length} route entries '
          '($passThrough pass-through), note="${d.live.statusNote}", '
          'currentStationCode=$code, resolved index=$i, '
          'live=${d.res.live}, source=${d.res.source.name}, '
          'delay=${d.live.delayMinutes}m, '
          'feed stoppages=${d.live.stationStatus.length}');

      expect(d.res.resolved, isTrue,
          reason: 'the feed code $code did not join onto the RailRadar route — '
              'that is a different bug, and this test cannot speak to the marker');
      expect(d.journey.stations[i].isPassThrough, isTrue,
          reason: 'the capture was taken with the train on a pass-through; if '
              'this fails the payload was re-captured elsewhere on the route');

      // The layout below the anchor must be a collapsed run for this to be the
      // reported shape.
      final layout = RailTrackLayout.build(
        state: _ready(
          journey: d.journey,
          fromIndex: i,
          progress: 0,
          delayMinutes: d.live.delayMinutes,
          live: d.res.live,
        ),
      );
      final anchorRow = layout.markerItemIndex!;
      final anchor = layout.items[anchorRow] as RailStationItem;
      final below = anchorRow + 1 < layout.items.length
          ? layout.items[anchorRow + 1].runtimeType.toString()
          : 'none';
      debugPrint('[live] 16525 anchor row=$anchorRow '
          '(${anchor.runtimeType}, height=${anchor.height}), row below=$below, '
          'markerY=${layout.markerY}, trainOffset=${layout.trainOffset}');

      // THE OLD RULE, EVALUATED ON THIS REAL STATE. Pre-fix the anchor was
      // RailMetrics.pipCenterY (26) for every row type, and ownership required
      // the whole ring's bottom edge to fit inside the row. On this real
      // pass-through row that is 26 + 22 = 48 against a 40px row: the row could
      // not keep its own marker and had to hand it down.
      const oldAnchorY = RailMetrics.pipCenterY;
      expect(oldAnchorY + TrainMarkerSlot.ringSizeHalf,
          greaterThan(anchor.height),
          reason: 'this real live state is not one the old rule could hold — '
              'the payload must have been re-captured at a different position');

      // And the new anchor does fit, on the dot rather than 11px below it.
      expect(layout.markerY, RailMetrics.minorPipCenterY);
      expect(layout.markerY! + TrainMarkerSlot.ringSizeHalf,
          lessThan(anchor.height));
    }, skip: live16525 == null);

    testWidgets('the marker renders at the real live position', (tester) async {
      useTallSurface(tester);
      final d = live16525!;
      final state = _ready(
        journey: d.journey,
        fromIndex: d.res.index,
        progress: 0,
        delayMinutes: d.live.delayMinutes,
        live: d.res.live,
      );

      await tester.pumpWidget(harness(state));
      await pumpFrames(tester);

      // Scroll the real position into view: a 165-entry route is far longer than
      // any viewport, and the sliver is lazy.
      final offset = RailTrackLayout.build(state: state).trainOffset!;
      final controller = ScrollController();
      await tester.pumpWidget(harness(state, controller: controller));
      await pumpFrames(tester);
      controller.jumpTo((offset - 300).clamp(0.0, controller.position.maxScrollExtent));
      await pumpFrames(tester);

      debugPrint('[live] 16525 marker owner = ${markerOwner(tester)}');
      await shoot(tester, 'live_16525_passthrough');

      expect(find.byType(TrainMarker), findsOneWidget,
          reason: 'no train icon at the real live position on the real route');
    }, skip: live16525 == null);

    testWidgets('a marker at every real index across the reported stretch',
        (tester) async {
      // Walks the train through the Thrisur → Palakkad → Kanjikode → Coimbatore
      // stretch of ITS OWN route, entry by entry, halts and pass-throughs alike,
      // at five progress fractions each. This is the "full pass-through-then-gap
      // sequence" rather than a single sample: every handoff boundary on that
      // stretch is crossed.
      useTallSurface(tester, size: const Size(1100, 1600));
      final d = live16525!;
      final stations = d.journey.stations;

      int idxOf(List<String> codes) => stations.indexWhere(
          (s) => codes.contains(s.code.trim().toUpperCase()));

      final start = idxOf(['TCR', 'THRISUR', 'TRIS']);
      final end = idxOf(['CBE', 'CBF']);
      expect(start, greaterThanOrEqualTo(0), reason: 'Thrisur not on the route');
      expect(end, greaterThan(start), reason: 'Coimbatore not after Thrisur');

      debugPrint('[live] walking 16525 route indices $start..$end '
          '(${stations[start].code} → ${stations[end].code}), '
          '${end - start + 1} entries');

      final owners = <String, int>{};
      var passThroughAnchors = 0;
      var gapHandoffs = 0;
      var oldRuleWouldDrop = 0;

      /// Replays the PRE-FIX rule on the same layout: anchor at
      /// [RailMetrics.pipCenterY] for every row type, ownership by the ring's
      /// bottom edge, and ONLY [RailStationItem] rows able to draw. Returns true
      /// when nothing on screen would have drawn the train.
      bool oldRuleDropsIt(RailTrackLayout layout, int anchorIdx, double frac) {
        final anchorRow = layout.items[anchorIdx] as RailStationItem;
        final oldY = RailMetrics.pipCenterY +
            (anchorRow.height - RailMetrics.pipCenterY) * frac;
        final offset = layout.offsetOfItem(anchorIdx) + oldY;
        for (var r = 0; r < layout.items.length; r++) {
          final row = layout.items[r];
          final localY = TrainMarkerSlot.localYFor(
            markerOffset: offset,
            rowTop: layout.offsetOfItem(r),
            rowHeight: row.height,
            isTrackStart: r == 0,
            isTrackEnd: r == layout.items.length - 1,
          );
          if (localY != null) return row is! RailStationItem;
        }
        return true;
      }

      for (var i = start; i <= end; i++) {
        if (stations[i].isPassThrough) passThroughAnchors++;
        for (final p in <double>[0, 0.25, 0.5, 0.75, 1.0]) {
          final state = _ready(
            journey: d.journey,
            fromIndex: i,
            progress: p,
            delayMinutes: d.live.delayMinutes,
            live: true,
          );
          final layout = RailTrackLayout.build(state: state);
          if (oldRuleDropsIt(layout, layout.markerItemIndex!, p)) {
            oldRuleWouldDrop++;
          }

          final controller = ScrollController();
          await tester.pumpWidget(harness(state, controller: controller));
          await pumpFrames(tester);
          final offset = layout.trainOffset!;
          controller.jumpTo(
              (offset - 260).clamp(0.0, controller.position.maxScrollExtent));
          await pumpFrames(tester);

          final owner = markerOwner(tester);
          owners[owner.split('(').first] =
              (owners[owner.split('(').first] ?? 0) + 1;
          if (owner == 'RailGapRow') gapHandoffs++;

          expect(find.byType(TrainMarker), findsOneWidget,
              reason: 'marker lost at real route index $i '
                  '(${stations[i].code} '
                  '${stations[i].isPassThrough ? "pass-through" : "stop"}) '
                  'progress ${p.toStringAsFixed(2)} — owner was $owner');
        }
      }

      final total = (end - start + 1) * 5;
      debugPrint('[live] stretch walk: $total states, '
          '$passThroughAnchors pass-through anchors, '
          '$gapHandoffs handoffs into a collapsed run, owners=$owners');
      debugPrint('[live] BEFORE/AFTER on these same real states: '
          'old rule drew nothing in $oldRuleWouldDrop of $total; '
          'new rule draws exactly one in $total of $total');
      expect(gapHandoffs, greaterThan(0),
          reason: 'the walk never exercised a gap-row handoff, so it did not '
              'cover the reported failure');
      expect(oldRuleWouldDrop, greaterThan(0),
          reason: 'if the old rule never dropped a marker on this real stretch, '
              'this walk is not exercising the reported bug');
    }, skip: live16525 == null);

    testWidgets('screenshot: a real gap-row handoff on the stretch',
        (tester) async {
      // Renders the state that used to show nothing: a real index on the
      // Palakkad–Coimbatore stretch, mid-segment, with the marker handed to the
      // collapsed run below the train's own row.
      useTallSurface(tester, size: const Size(1100, 1500));
      final d = live16525!;
      final stations = d.journey.stations;
      final pgt = stations.indexWhere(
          (s) => s.code.trim().toUpperCase() == 'PGT');
      expect(pgt, greaterThanOrEqualTo(0), reason: 'Palakkad not on the route');

      // Find a (index, progress) on this real route whose marker lands in a gap
      // row, so the screenshot shows the case that used to be blank.
      for (var i = pgt; i < pgt + 8 && i < stations.length - 1; i++) {
        for (final p in <double>[0.5, 0.75, 0.25]) {
          final state = _ready(
            journey: d.journey,
            fromIndex: i,
            progress: p,
            delayMinutes: d.live.delayMinutes,
            live: true,
          );
          final controller = ScrollController();
          await tester.pumpWidget(harness(state, controller: controller));
          await pumpFrames(tester);
          final offset = RailTrackLayout.build(state: state).trainOffset!;
          controller.jumpTo(
              (offset - 420).clamp(0.0, controller.position.maxScrollExtent));
          await pumpFrames(tester);

          if (markerOwner(tester) == 'RailGapRow') {
            debugPrint('[live] gap-handoff screenshot: real index $i '
                '(${stations[i].code}, '
                '${stations[i].isPassThrough ? "pass-through" : "stop"}), '
                'progress $p, owner=RailGapRow');
            await shoot(tester, 'live_16525_gap_handoff');
            expect(find.byType(TrainMarker), findsOneWidget);
            return;
          }
        }
      }
      fail('no gap-row handoff found near Palakkad on the real route');
    }, skip: live16525 == null);
  });

  group('12601 — Coimbatore stretch, stoppage anchor with a real delay', () {
    testWidgets('renders at the real position and keeps the delay', (tester) async {
      useTallSurface(tester);
      final d = live12601!;
      debugPrint('[live] 12601 ${d.journey.trainName}: note="${d.live.statusNote}", '
          'code=${d.live.currentStationCode}, index=${d.res.index}, '
          'live=${d.res.live}, delay=${d.live.delayMinutes}m, '
          'pass-through=${d.journey.stations.where((s) => s.isPassThrough).length}');

      expect(d.res.resolved, isTrue);
      expect(d.live.delayMinutes, greaterThan(0),
          reason: 'the capture was taken with this train running late');

      final state = _ready(
        journey: d.journey,
        fromIndex: d.res.index,
        progress: 0,
        delayMinutes: d.live.delayMinutes,
        live: d.res.live,
      );
      final controller = ScrollController();
      await tester.pumpWidget(harness(state, controller: controller));
      await pumpFrames(tester);
      final offset = RailTrackLayout.build(state: state).trainOffset!;
      controller.jumpTo(
          (offset - 300).clamp(0.0, controller.position.maxScrollExtent));
      await pumpFrames(tester);

      debugPrint('[live] 12601 marker owner = ${markerOwner(tester)}');
      await shoot(tester, 'live_12601_stoppage');

      expect(find.byType(TrainMarker), findsOneWidget);
    }, skip: live12601 == null);
  });

  group('the state.live gate, on real data', () {
    testWidgets('a resolved live fix SHOWS the marker', (tester) async {
      // The regression check for the showMarker change: it must only suppress
      // the invented position, never a real one.
      useTallSurface(tester);
      final d = live16525!;
      final state = _ready(
        journey: d.journey,
        fromIndex: d.res.index,
        progress: 0,
        delayMinutes: d.live.delayMinutes,
        live: d.res.live,
      );
      expect(state.live, isTrue, reason: 'real resolved fix must be live');

      final controller = ScrollController();
      await tester.pumpWidget(harness(state, controller: controller));
      await pumpFrames(tester);
      final offset = RailTrackLayout.build(state: state).trainOffset!;
      controller.jumpTo(
          (offset - 300).clamp(0.0, controller.position.maxScrollExtent));
      await pumpFrames(tester);

      expect(find.byType(TrainMarker), findsOneWidget);
    }, skip: live16525 == null);

    testWidgets('an UNRESOLVED code suppresses it, as the feed really reports',
        (tester) async {
      // Today's 16525 payload is the honest version of this: RailKit answered
      // "Yet to start from its source" with an EMPTY currentStationCode, so
      // PositionResolution finds nothing, live is false, and fromIndex 0 is a
      // default rather than an observation. Drawing a train on the origin from
      // that is the invented position the gate exists to stop.
      final today = _load('track_16525.json');
      final route = _load('route_16525.json');
      if (today == null || route == null) return;

      final journey = journeyFromRailRadarRoute(route['data'])!;
      final live = liveStatusFromRailkitTrack(today['data']);
      if (live == null) {
        // No usable live block at all is an even stronger form of "no observed
        // position": the controller reports live: false and nothing is drawn.
        debugPrint('[live] 16525 today: payload carried no live status block');
        useTallSurface(tester);
        await tester.pumpWidget(harness(_ready(
          journey: journey,
          fromIndex: 0,
          progress: 0,
          delayMinutes: 0,
          live: false,
        )));
        await pumpFrames(tester);
        expect(find.byType(TrainMarker), findsNothing);
        return;
      }
      final res =
          PositionResolution.resolve(journey.stations, live.currentStationCode);
      debugPrint('[live] 16525 today: note="${live.statusNote}", '
          'started=${live.started}, code="${live.currentStationCode}", '
          'resolved=${res.resolved}, live=${res.live}, '
          'source=${res.source.name}');

      expect(res.resolved, isFalse,
          reason: 'the not-started payload reports no usable station code');

      useTallSurface(tester);
      await tester.pumpWidget(harness(_ready(
        journey: journey,
        fromIndex: 0,
        progress: 0,
        delayMinutes: live.delayMinutes,
        live: res.live,
      )));
      await pumpFrames(tester);

      expect(find.byType(TrainMarker), findsNothing,
          reason: 'a default fromIndex must not be drawn as a position');
    }, skip: live16525 == null);
  });

  group('cabin code fallback and not-started feed detection', () {
    test(
        'resolveFromStoppages places 16525 at last observed stoppage when '
        'currentStationCode is an intermediate cabin omitted from route', () {
      final live = liveStatusFromRailkitTrack({
        'trainNo': '16525',
        'trainName': 'CAPE SBC EXPRESS',
        'date': '02-Dec-2026',
        'statusNote': 'Departed from JOLARPETTAI A(JTJA) at 03:31 03-Dec',
        'currentStationCode': 'JTJA',
        'timeline': [
          {
            'type': 'stoppage',
            'status': 'passed',
            'stationCode': 'CAPE',
            'stationName': 'Kanniyakumari',
            'arrival': {'scheduled': 'SRC', 'actual': 'SRC', 'delay': ''},
            'departure': {
              'scheduled': '10:10 02-Dec',
              'actual': '10:10 02-Dec',
              'delay': 'On Time',
            },
          },
          {
            'type': 'stoppage',
            'status': 'passed',
            'stationCode': 'TPT',
            'stationName': 'Tirupattur Jn',
            'arrival': {
              'scheduled': '03:15 03-Dec',
              'actual': '03:17 03-Dec',
              'delay': '2 Min',
            },
            'departure': {
              'scheduled': '03:17 03-Dec',
              'actual': '03:19 03-Dec',
              'delay': '2 Min',
            },
          },
          {
            'type': 'intermediate',
            'status': 'current',
            'stationCode': 'JTJA',
            'stationName': 'JOLARPETTAI A',
          },
          {
            'type': 'stoppage',
            'status': 'upcoming',
            'stationCode': 'JTJ',
            'stationName': 'Jolarpettai Jn',
            'arrival': {
              'scheduled': '03:45 03-Dec',
              'actual': '03:45 03-Dec*',
              'delay': 'On Time',
            },
            'departure': {
              'scheduled': '03:47 03-Dec',
              'actual': '03:47 03-Dec*',
              'delay': 'On Time',
            },
          },
        ],
      })!;

      final stations = <Station>[
        Station(code: 'CAPE', name: 'Kanniyakumari', distanceFromOriginKm: 0),
        Station(code: 'NCJ', name: 'Nagercoil Jn', distanceFromOriginKm: 15.5),
        Station(code: 'TPT', name: 'Tirupattur Jn', distanceFromOriginKm: 750),
        Station(code: 'JTJ', name: 'Jolarpettai Jn', distanceFromOriginKm: 758),
      ];

      expect(live.started, isTrue);
      final direct =
          PositionResolution.resolve(stations, live.currentStationCode);
      expect(direct.resolved, isFalse,
          reason: 'cabin code JTJA is absent from RailRadar route');

      final fallback =
          PositionResolution.resolveFromStoppages(stations, live.stationStatus);
      expect(fallback.resolved, isTrue);
      expect(fallback.live, isTrue);
      expect(fallback.index, 2);
      expect(fallback.code, 'TPT');
    });

    test('liveStatusFromRailkitTrack marks un-departed trains not started', () {
      final yetToStart = liveStatusFromRailkitTrack({
        'trainNo': '16525',
        'statusNote': 'Yet to start from its source',
        'currentStationCode': '',
        'timeline': [
          {
            'type': 'stoppage',
            'status': 'upcoming',
            'stationCode': 'CAPE',
            'stationName': 'Kanniyakumari',
            'arrival': {'scheduled': 'SRC', 'actual': 'SRC', 'delay': ''},
            'departure': {
              'scheduled': '10:10 04-Dec',
              'actual': '10:10 04-Dec*',
              'delay': 'On Time',
            },
          },
        ],
      })!;
      expect(yetToStart.started, isFalse);

      final originEcho = liveStatusFromRailkitTrack({
        'trainNo': '12951',
        'date': '12-Aug-2026',
        'statusNote': '',
        'timeline': [
          {
            'type': 'stoppage',
            'status': 'current',
            'stationCode': 'MMCT',
            'stationName': 'Mumbai Central',
            'arrival': {'scheduled': 'SRC', 'actual': 'SRC', 'delay': ''},
            'departure': {
              'scheduled': '17:00 12-Aug',
              'actual': '17:00 12-Aug*',
              'delay': 'On Time',
            },
          },
          {
            'type': 'stoppage',
            'status': 'upcoming',
            'stationCode': 'BVI',
            'stationName': 'Borivali',
            'arrival': {
              'scheduled': '17:20 12-Aug',
              'actual': '17:20 12-Aug*',
              'delay': 'On Time',
            },
            'departure': {
              'scheduled': '17:22 12-Aug',
              'actual': '17:22 12-Aug*',
              'delay': 'On Time',
            },
          },
        ],
      })!;
      expect(originEcho.started, isFalse);
    });
  });
}
