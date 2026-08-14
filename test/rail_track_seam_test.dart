// PIXEL tests for the continuity of the rail bar and the pass-through row tint.
//
// WHY THIS EXISTS AND WHY IT IS NOT A UNIT TEST. Every row paints its own slice
// of the vertical track bar, so the rail is only continuous if adjacent slices
// actually meet on the raster. Logical-rect assertions cannot see that: the
// painter unit tests in rail_track_painter_test.dart happily passed while the
// rail was visibly broken above and below every pass-through station, because the
// break came from a SIBLING widget (an opaque row tint) painting over the join,
// not from the rects the painter emitted.
//
// So these tests rasterise the real widget tree and walk pixels. Any boundary
// that is not solid reports its exact y.
//
// THE TESTS ARE RUN AT SEVERAL DEVICE PIXEL RATIOS, INCLUDING FRACTIONAL ONES.
// This is not padding the suite. Row heights carry the proportional distance
// spacing and are fractional, so a row boundary lands on a fractional logical y;
// at dpr 1 that still often falls on a whole device pixel, which hides the whole
// class of antialiasing seams. At 2.625 (a common Android dpr) or 1.5 (a zoomed
// Chrome tab, which is where the bug was reported from) it does not. A seam that
// only appears at fractional dpr is exactly the kind that looks fine in a test
// and broken on a phone.
//
// VERIFIED TO FAIL AGAINST THE BUGS THEY GUARD. A pixel test nobody has watched
// fail proves nothing, so both controls have been run:
//
//  * Rail continuity: with the pre-fix rail_station_row.dart and
//    rail_track_painter.dart restored, `the rail is unbroken through an EXPANDED
//    pass-through run` reports breaks at six y values — one per pass-through row.
//  * The tint's visibility: replace the opaque row tint in rail_station_row.dart
//    with the ~4% overlay it briefly used (`0x0AFFFFFF` / `0x0A000000`) and
//    `pass-through rows read as clearly distinct from stops` fails in both themes
//    at every ratio with a measured step of 10 against a floor of 30. That control
//    also fails `no hairline between consecutive tints`, because the tint's 1px
//    seam bleed doubles a translucent wash's alpha in the overlap — the bleed is
//    only correct for an opaque fill, which is noted at `_tintSeamBleed`.
//  * The tint's width: wrap the sliver in [realisticHarness] back in
//    `SliverPadding(left: 10, right: 6)` — where the real screen used to keep it —
//    and `the pass-through tint reaches both screen edges` fails in both themes at
//    every ratio. Both halves of it were watched fail: the layout assertion reports
//    a row starting at x=10 instead of 0, and with that assertion neutered the
//    pixel walk reports device x=0 reading as bare background.
//
// NOTE THAT SECOND CONTROL IS INVERTED FROM WHAT IT ONCE WAS. The tint started
// opaque, was made faint to remove the visible edge between rows, then was
// deliberately restored to opaque because the band is the at-a-glance cue for which
// stations are skipped. The edge is now an accepted tradeoff. Only the tint colour
// and this one assertion moved; the rail-continuity fixes never changed.
//
// A THIRD CONTROL WORTH KNOWING ABOUT, because it caught a bug in this file rather
// than in the app: tightening a tint threshold must fail in BOTH themes. It once
// failed only in dark, which is how the missing opaque backdrop was found — see
// [backdropFor]. If a threshold here ever looks suspiciously easy to satisfy,
// tighten it and check that it fails for the reason you expect.
//
// If you change either fix, re-run the matching control.
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_staggered_animations/flutter_staggered_animations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:my_train/models/delay_status.dart';
import 'package:my_train/models/journey.dart';
import 'package:my_train/models/live_position.dart';
import 'package:my_train/models/station.dart';
import 'package:my_train/models/tracking_state.dart';
import 'package:my_train/theme/glass_theme.dart';
import 'package:my_train/widgets/rail_track/rail_station_row.dart';
import 'package:my_train/widgets/rail_track/rail_track_layout.dart';
import 'package:my_train/widgets/rail_track/rail_track_painter.dart';
import 'package:my_train/widgets/rail_track/rail_track_timeline.dart';
import 'package:my_train/widgets/rail_track/train_marker.dart';

const Key kCaptureKey = Key('rail-capture');

/// True when a sampled pixel is rail paint — the bar or a dot — rather than
/// background, tint, or a hole in the rail.
///
/// THE CHANNEL IS PER-THEME BECAUSE THE PALETTES INVERT. In dark the rail is the
/// bluest thing at the bar's x; in light the background is (a near-white surface
/// has blue 251, well above the light bar's 146), so blue is useless there and red
/// separates cleanly instead:
///
///          railBar        railDot      background    ~4% tint over bg
///   dark   b=126          b=234        b~18          b~27
///   light  r=47           r=18         r~250         r~241
///
/// Thresholds sit in the empty band between rail and not-rail, so they tolerate
/// antialiasing at a dot's edge without tolerating a hairline of tint.
bool isRail(({int r, int g, int b}) px, Brightness brightness) =>
    switch (brightness) {
      Brightness.dark => px.b >= 100,
      Brightness.light => px.r <= 120,
    };

/// Largest per-channel difference between two samples. Used instead of a
/// luminance metric so a tint that shifts only one channel still registers.
int channelDelta(({int r, int g, int b}) a, ({int r, int g, int b}) b) {
  final dr = (a.r - b.r).abs();
  final dg = (a.g - b.g).abs();
  final db = (a.b - b.b).abs();
  return dr > dg ? (dr > db ? dr : db) : (dg > db ? dg : db);
}

/// FLOOR on the step between a tinted (pass-through) row and an untinted
/// neighbour.
///
/// A MINIMUM, NOT A MAXIMUM — THIS ASSERTION WAS DELIBERATELY INVERTED. It briefly
/// capped the step at 18, to remove the visible edge between a tinted row and its
/// neighbour. That was reversed on purpose: the band is the at-a-glance cue for
/// which stations the train skips, so it has to be plainly visible, and the edge it
/// creates is an accepted tradeoff. The test now fails if the tint becomes too
/// faint to see rather than if it becomes too strong.
///
/// 30 sits below both measured values — 72 on dark, 41 on light — with enough room
/// that ordinary antialiasing cannot trip it, while still catching a regression to
/// anything wash-like. The old 4% overlay measured 10 and fails this.
const int kMinRowTintStep = 30;

/// How closely two samples inside one continuous run of tinted rows must agree.
/// Tighter than [kMaxRowTintStep] because within a run there is no intended
/// change at all — any difference here is a seam.
const int kMaxTintSeam = 6;

Station st(
  String code,
  double km, {
  bool passThrough = false,
  String platform = '3',
}) {
  return Station(
    code: code,
    name: 'Station $code',
    distanceFromOriginKm: km,
    scheduledArrival: DateTime(2026, 7, 19, 6, 0),
    scheduledDeparture: DateTime(2026, 7, 19, 6, 2),
    platform: platform,
    isPassThrough: passThrough,
  );
}

TrackingReady ready(List<Station> stations) {
  return TrackingReady(
    journey: Journey(
      trainNumber: '16525',
      trainName: 'Test Express',
      stations: stations,
    ),
    position: LivePosition(
      fromIndex: 0,
      segmentProgress: 0,
      status: DelayStatus.onTime,
      delayMinutes: 0,
      updatedAt: DateTime(2026, 7, 19, 6, 0),
    ),
    // No marker: the 44px TrainMarker ring would legitimately cover the bar and
    // muddy the scan. Continuity is a property of the bar, not of the marker.
    live: false,
  );
}

/// An opaque stand-in for the app's aurora background, INSIDE the captured
/// boundary.
///
/// NOT COSMETIC — THE TESTS ARE VACUOUS WITHOUT IT. [kCaptureKey]'s
/// RepaintBoundary wraps the scroll view, which is the Scaffold's `body`; the
/// Scaffold paints its background *behind* the body and therefore outside the
/// boundary. So a capture of the bare tree has TRANSPARENT pixels wherever no
/// widget painted, and `toImage` returns them premultiplied as (0, 0, 0).
///
/// That silently defeated two assertions. The light-theme rail scan asks for
/// `r <= 120`, which transparent black satisfies, so a genuine gap in the rail
/// would have counted as rail. And the light-theme tint step measured 0, because
/// 4% black over nothing is still nothing — the test passed with the step ceiling
/// set to 1, which is impossible for a tint that is visible on screen.
///
/// Colours follow each palette's own surface: the dark theme's comment in
/// glass_theme.dart says it "sits on true black", and light sits on its mesh.
Color backdropFor(Brightness brightness) => brightness == Brightness.dark
    ? const Color(0xFF000000)
    : GlassTheme.light.mesh.first;

Widget harness(TrackingReady state, {Brightness brightness = Brightness.dark}) {
  return ProviderScope(
    child: MaterialApp(
      theme: ThemeData(
        brightness: brightness,
        extensions: <ThemeExtension<dynamic>>[
          brightness == Brightness.dark ? GlassTheme.dark : GlassTheme.light,
        ],
      ),
      home: Scaffold(
        body: RepaintBoundary(
          key: kCaptureKey,
          child: ColoredBox(
            color: backdropFor(brightness),
            child: AnimationLimiter(
              child: CustomScrollView(
                slivers: [RailTrackTimelineSliver(state: state)],
              ),
            ),
          ),
        ),
      ),
    ),
  );
}

/// Reproduces how `live_tracking_screen.dart` really hosts the timeline, because
/// the bare [harness] above does not and the difference is exactly the kind that
/// hides a seam.
///
/// MUST KEEP MIRRORING THAT SCREEN. Two things matter:
///
///  * NO horizontal SliverPadding. There was one — `left: 10, right: 6` — and it
///    is why `the pass-through tint reaches both screen edges` exists: the row box
///    was 16px narrower than the screen, so the tint could not reach the edges.
///    The inset moved into the rows themselves
///    ([RailMetrics.trackInsetLeft]/[RailMetrics.trackInsetRight]). If it is ever
///    reintroduced above the rows, that test fails, which is the point.
///  * Preceding slivers of FRACTIONAL height, plus a scroll. The real screen puts
///    a hero card, an offline notice and a section label above the track, so the
///    list begins at a fractional scroll offset and every row boundary lands on a
///    fractional y. At scroll offset 0 with whole-number row heights, a whole
///    class of antialiasing seams simply cannot appear.
Widget realisticHarness(
  TrackingReady state,
  ScrollController controller, {
  Brightness brightness = Brightness.dark,
}) {
  return ProviderScope(
    child: MaterialApp(
      theme: ThemeData(
        brightness: brightness,
        extensions: <ThemeExtension<dynamic>>[
          brightness == Brightness.dark ? GlassTheme.dark : GlassTheme.light,
        ],
      ),
      home: Scaffold(
        body: RepaintBoundary(
          key: kCaptureKey,
          child: ColoredBox(
            color: backdropFor(brightness),
            child: AnimationLimiter(
              child: CustomScrollView(
                controller: controller,
                slivers: [
                  const SliverToBoxAdapter(child: SizedBox(height: 137.4)),
                  const SliverToBoxAdapter(child: SizedBox(height: 41.7)),
                  RailTrackTimelineSliver(
                    state: state,
                    scrollController: controller,
                  ),
                  const SliverToBoxAdapter(child: SizedBox(height: 400)),
                ],
              ),
            ),
          ),
        ),
      ),
    ),
  );
}

Future<void> pumpFrames(WidgetTester tester) async {
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 800));
  await tester.pump(const Duration(milliseconds: 800));
}

/// A rasterised snapshot, sampled in LOGICAL coordinates.
class Shot {
  Shot(this._bytes, this.width, this.height, this.dpr);

  final ByteData _bytes;
  final int width;
  final int height;
  final double dpr;

  /// MUST BE CALLED INSIDE [WidgetTester.runAsync] — see [capture]. Rasterising
  /// and reading back an image are real async operations; on the fake async clock
  /// a widget test runs under, their futures never complete and the test hangs
  /// forever instead of failing. `matchesGoldenFile` does the same internally.
  static Future<Shot> take(WidgetTester tester, double dpr) async {
    final boundary = tester.renderObject<RenderRepaintBoundary>(
      find.byKey(kCaptureKey),
    );
    final ui.Image image = await boundary.toImage(pixelRatio: dpr);
    final data = await image.toByteData(format: ui.ImageByteFormat.rawRgba);
    final shot = Shot(data!, image.width, image.height, dpr);
    image.dispose();
    return shot;
  }

  static Future<Shot> capture(WidgetTester tester, double dpr) async {
    final shot = await tester.runAsync(() => Shot.take(tester, dpr));
    return shot!;
  }

  bool contains(double lx, double ly) {
    final x = (lx * dpr).round();
    final y = (ly * dpr).round();
    return x >= 0 && x < width && y >= 0 && y < height;
  }

  /// Full RGB at a LOGICAL coordinate.
  ({int r, int g, int b}) rgbAt(double lx, double ly) {
    final x = (lx * dpr).round().clamp(0, width - 1);
    final y = (ly * dpr).round().clamp(0, height - 1);
    return rgbAtDevice(x, y);
  }

  /// Full RGB at an exact DEVICE pixel.
  ///
  /// The edge tests address the first and last pixel column of the surface, where
  /// logical-to-device rounding is the difference between sampling the edge and
  /// sampling one pixel inside it — precisely the pixel a gap would occupy.
  ({int r, int g, int b}) rgbAtDevice(int x, int y) {
    final cx = x.clamp(0, width - 1);
    final cy = y.clamp(0, height - 1);
    final i = (cy * width + cx) * 4;
    return (
      r: _bytes.getUint8(i),
      g: _bytes.getUint8(i + 1),
      b: _bytes.getUint8(i + 2),
    );
  }
}

void main() {
  // A route whose pass-through stations sit between ordinary stops, which is the
  // arrangement in the bug report (Wadakancheri -> five "Passes" rows ->
  // Ottappalam -> four more -> Palakkad Jn). Deliberately un-round distances, so
  // the proportional spacing produces FRACTIONAL row heights and therefore
  // fractional row boundaries — the condition seams need.
  List<Station> route() => [
        st('A', 0),
        st('B', 41.3),
        st('P1', 52.7, passThrough: true),
        st('P2', 61.1, passThrough: true),
        st('P3', 70.9, passThrough: true),
        st('P4', 79.3, passThrough: true),
        st('C', 110.7),
        st('P5', 122.1, passThrough: true),
        st('P6', 133.9, passThrough: true),
        st('D', 160.3),
        st('E', 211.7),
      ];

  /// Narrow and tall: the whole route must be laid out AND painted inside the
  /// captured boundary, since a row scrolled out of the viewport paints nothing
  /// and would read as a false break.
  void useSurface(WidgetTester tester, double dpr) {
    tester.view.physicalSize = Size(420 * dpr, 1400 * dpr);
    tester.view.devicePixelRatio = dpr;
    addTearDown(tester.view.reset);
  }

  /// Opens every collapsed run by tapping the station that owns it.
  ///
  /// The collapsed stretch itself is inert (see [RailGapRow]) — the owning station
  /// row is the trigger, and its whole box is the target. Re-finds on each pass
  /// rather than caching elements: expanding a run rebuilds the sliver, which
  /// defunctions any element found before the tap.
  Future<void> expandAllRuns(WidgetTester tester) async {
    for (var guard = 0; guard < 10; guard++) {
      final rows = find.byType(RailStationRow);
      var tapped = false;
      for (var i = 0; i < rows.evaluate().length; i++) {
        final w = tester.widget<RailStationRow>(rows.at(i));
        if (w.hiddenAfterCount == 0 || w.localsExpanded) continue;
        final r = tester.getRect(rows.at(i));
        // Near the top of the row rather than its centre: these rows carry the
        // proportional distance spacing, so a centre can fall below the viewport,
        // and an off-screen point cannot be tapped.
        await tester.tapAt(Offset(r.center.dx, r.top + 8));
        await pumpFrames(tester);
        tapped = true;
        break;
      }
      if (!tapped) return;
    }
    fail('collapsed runs did not open within 10 taps');
  }

  /// The bar's centre x. Every row type resolves its gutter from the same
  /// [RailMetrics] origin, so any row's gutter gives the same answer.
  double barCentreX(WidgetTester tester) =>
      tester.getRect(find.byType(RailTrackPaint).first).center.dx;

  /// The rail's true vertical extent: it starts at the origin row's dot and stops
  /// at the terminus row's dot, by design. Inset by 1 at each end so a scan does
  /// not straddle the bar's own antialiased cap.
  ({double top, double bottom}) railExtent(WidgetTester tester) {
    final rows = find.byType(RailStationRow);
    return (
      top: tester.getRect(rows.first).top + RailMetrics.pipCenterY + 1,
      bottom: tester.getRect(rows.last).top + RailMetrics.pipCenterY - 1,
    );
  }

  /// Every pass-through row's rect, in layout order.
  List<Rect> passRowRects(WidgetTester tester) {
    final out = <Rect>[];
    final n = find.byType(RailStationRow).evaluate().length;
    for (var i = 0; i < n; i++) {
      final f = find.byType(RailStationRow).at(i);
      if (tester.widget<RailStationRow>(f).item.station.isPassThrough) {
        out.add(tester.getRect(f));
      }
    }
    return out;
  }

  /// Vertical bands where something is *entitled* to cover the bar, and which every
  /// rail scan therefore skips.
  ///
  /// Only the train marker qualifies: it is a [TrainMarker.ringSize] ring centred
  /// on the rail, so it opaquely covers roughly 44px of bar by design.
  ///
  /// WHY THIS IS NEEDED EVEN THOUGH THE FIXTURES ASK FOR NO MARKER. [ready] passes
  /// `live: false` precisely so no marker is drawn, and one is drawn anyway — the
  /// same pre-existing defect that makes `train marker is absent when the journey
  /// is not live` fail in rail_track_timeline_test.dart, at HEAD as well as here.
  /// Excluding the footprint keeps these tests measuring the rail instead of
  /// silently depending on which way that defect goes.
  ///
  /// Finding this mattered: before the exclusion the DARK scans were passing
  /// spuriously across the marker, because the marker's violet has a blue channel
  /// of 243 and the dark discriminator only asks for blue >= 100. The light theme
  /// is what exposed it.
  List<({double top, double bottom})> markerBands(WidgetTester tester) {
    final out = <({double top, double bottom})>[];
    final n = find.byType(TrainMarker).evaluate().length;
    for (var i = 0; i < n; i++) {
      final r = tester.getRect(find.byType(TrainMarker).at(i));
      // A pixel of slack each side for the ring's antialiased edge.
      out.add((top: r.top - 1.5, bottom: r.bottom + 1.5));
    }
    return out;
  }

  /// Every logical y between [top] and [bottom] where column [x] is not rail.
  /// Steps by a third of a device pixel so a sub-pixel hairline cannot be
  /// stepped over. [skip] holds bands where the bar is legitimately covered.
  List<String> scanRail(
    Shot shot,
    double x,
    double top,
    double bottom,
    Brightness brightness, {
    List<({double top, double bottom})> skip = const [],
  }) {
    final bad = <String>[];
    final step = 1 / (3 * shot.dpr);
    outer:
    for (var y = top; y <= bottom; y += step) {
      for (final band in skip) {
        if (y >= band.top && y <= band.bottom) continue outer;
      }
      if (!isRail(shot.rgbAt(x, y), brightness)) {
        bad.add(y.toStringAsFixed(2));
      }
    }
    return bad;
  }

  /// Every station row's rect paired with whether it is a pass-through, in layout
  /// order. Needed for the tint tests, which have to compare a tinted row against
  /// its untinted neighbour.
  List<({Rect rect, bool passes})> allRowRects(WidgetTester tester) {
    final out = <({Rect rect, bool passes})>[];
    final n = find.byType(RailStationRow).evaluate().length;
    for (var i = 0; i < n; i++) {
      final f = find.byType(RailStationRow).at(i);
      out.add((
        rect: tester.getRect(f),
        passes: tester.widget<RailStationRow>(f).item.station.isPassThrough,
      ));
    }
    return out;
  }

  // ---------------------------------------------------------------------------
  // The rail bar, and the row tint, in both themes at three pixel ratios
  // ---------------------------------------------------------------------------

  for (final brightness in Brightness.values) {
    for (final dpr in <double>[1.0, 1.5, 2.625]) {
      group('${brightness.name} @ dpr $dpr', () {
        testWidgets('the rail is unbroken with runs collapsed', (tester) async {
          useSurface(tester, dpr);
          await tester
              .pumpWidget(harness(ready(route()), brightness: brightness));
          await pumpFrames(tester);

          final shot = await Shot.capture(tester, dpr);
          final e = railExtent(tester);
          expect(shot.contains(barCentreX(tester), e.bottom), isTrue,
              reason: 'the whole route must fit inside the captured surface, '
                  'or unpainted rows would read as breaks');

          expect(
              scanRail(shot, barCentreX(tester), e.top, e.bottom, brightness,
                  skip: markerBands(tester)),
              isEmpty,
              reason: 'a collapsed gap row does not meet the station rows '
                  'around it');
        });

        testWidgets('the rail is unbroken through an EXPANDED pass-through run',
            (tester) async {
          // Expanding a run replaces the single gap row with one row per
          // pass-through station, and each of those carries a tint that used to
          // paint over the join.
          useSurface(tester, dpr);
          await tester
              .pumpWidget(harness(ready(route()), brightness: brightness));
          await pumpFrames(tester);

          // Open both runs, so the scan crosses every kind of join: stop->pass,
          // pass->pass, pass->stop and stop->stop.
          await expandAllRuns(tester);
          expect(find.text('Station P1'), findsOneWidget);
          expect(find.text('Station P6'), findsOneWidget);

          final shot = await Shot.capture(tester, dpr);
          final e = railExtent(tester);

          expect(
              scanRail(shot, barCentreX(tester), e.top, e.bottom, brightness,
                  skip: markerBands(tester)),
              isEmpty,
              reason: 'a pass-through row is cutting the bar');
        });

        testWidgets('the rail is unbroken across the full width of the bar',
            (tester) async {
          // Not just the centre line: a break caused by a row tint spans the
          // bar's whole width. Inset by 1px each side to stay clear of the bar's
          // own antialiased vertical edges.
          useSurface(tester, dpr);
          await tester
              .pumpWidget(harness(ready(route()), brightness: brightness));
          await pumpFrames(tester);
          await expandAllRuns(tester);

          final shot = await Shot.capture(tester, dpr);
          final e = railExtent(tester);
          final cx = barCentreX(tester);
          final skip = markerBands(tester);

          for (final dx in [
            -RailMetrics.barWidth / 2 + 1,
            0.0,
            RailMetrics.barWidth / 2 - 1,
          ]) {
            expect(
                scanRail(shot, cx + dx, e.top, e.bottom, brightness,
                    skip: skip),
                isEmpty,
                reason: 'broken at dx=$dx from the bar centre');
          }
        });

        // ---------------------------------------------------------------------
        // The pass-through row tint — the reported "divider line"
        // ---------------------------------------------------------------------

        testWidgets('pass-through rows read as clearly distinct from stops',
            (tester) async {
          // THE INTENDED BEHAVIOUR, AND THIS TEST WAS INVERTED TO MATCH IT.
          //
          // It used to assert the opposite — that the step between a tinted row and
          // an untinted one stayed UNDER a ceiling, so no edge was visible. The
          // product decision reversed: a user scanning a long route has to be able
          // to tell skipped stations from stops without reading the label, so the
          // band must be obvious and the resulting edge is accepted.
          //
          // Measures the step across every stop/pass boundary and requires it to
          // clear kMinRowTintStep. A regression to a low-contrast wash fails here.
          useSurface(tester, dpr);
          await tester
              .pumpWidget(harness(ready(route()), brightness: brightness));
          await pumpFrames(tester);
          await expandAllRuns(tester);

          final shot = await Shot.capture(tester, dpr);
          // In the gutter, clear of the bar (half-width 5) and the dot
          // (half-width ~7). The gutter carries no text, so nothing but the row
          // background is sampled.
          final x = barCentreX(tester) - 16;

          final rows = allRowRects(tester);
          var checked = 0;
          for (var i = 0; i + 1 < rows.length; i++) {
            final a = rows[i];
            final b = rows[i + 1];
            if (a.passes == b.passes) continue; // no intended change here
            if ((b.rect.top - a.rect.bottom).abs() > 0.6) continue;
            checked++;

            // Sample well inside each row rather than at the boundary, so this
            // measures the intended step and not antialiasing.
            final above = shot.rgbAt(x, a.rect.bottom - 3);
            final below = shot.rgbAt(x, b.rect.top + 3);

            expect(channelDelta(above, below),
                greaterThanOrEqualTo(kMinRowTintStep),
                reason: 'pass-through tint is too faint to see between row $i '
                    '(passes=${a.passes}) and row ${i + 1} '
                    '(passes=${b.passes}) at y='
                    '${a.rect.bottom.toStringAsFixed(2)} — $above vs $below');
          }
          expect(checked, greaterThanOrEqualTo(4),
              reason: 'the route must actually contain stop/pass transitions '
                  'for this test to mean anything');
        });

        testWidgets('no hairline between consecutive tints', (tester) async {
          // DISTINCT FROM THE ACCEPTED EDGE ABOVE. The step where a tinted row
          // meets an UNTINTED one is intentional. A step at a boundary between two
          // TINTED rows is not — inside a run of passes there is no intended change
          // at all, so any difference there is a stripe through the middle of the
          // block.
          //
          // This matters more now that the tint is opaque again. Two opaque bands
          // meeting on a fractional row boundary each antialias against the
          // background over the shared device pixel, and two partial coverages do
          // not composite back to full, which is exactly how a hairline appears.
          // A translucent wash was immune to that; this is not, so the assertion
          // stays.
          useSurface(tester, dpr);
          await tester
              .pumpWidget(harness(ready(route()), brightness: brightness));
          await pumpFrames(tester);
          await expandAllRuns(tester);

          final shot = await Shot.capture(tester, dpr);
          final x = barCentreX(tester) - 16;

          final rects = passRowRects(tester);
          expect(rects.length, 6, reason: 'both runs must be open');

          var checked = 0;
          final step = 1 / (3 * dpr);
          for (var i = 0; i + 1 < rects.length; i++) {
            final a = rects[i];
            final b = rects[i + 1];
            // Only adjacent pass rows share a boundary; the two runs are
            // separated by an ordinary station.
            if ((b.top - a.bottom).abs() > 0.6) continue;
            checked++;

            final reference = shot.rgbAt(x, a.bottom - 4);
            for (var y = a.bottom - 1; y <= a.bottom + 1; y += step) {
              expect(channelDelta(shot.rgbAt(x, y), reference),
                  lessThanOrEqualTo(kMaxTintSeam),
                  reason: 'seam inside a run of tinted rows at y='
                      '${y.toStringAsFixed(2)}, between pass rows $i and '
                      '${i + 1}');
            }
          }
          expect(checked, 4,
              reason: 'expected 4 internal pass-to-pass boundaries (P1-P2, '
                  'P2-P3, P3-P4 in the first run, P5-P6 in the second)');
        });

        // ---------------------------------------------------------------------
        // The real screen's hosting conditions
        // ---------------------------------------------------------------------

        testWidgets('the pass-through tint reaches both screen edges',
            (tester) async {
          // THE GAP THIS EXISTS FOR. The tint stopped 10px short on the left and
          // 6px short on the right, leaving two strips of untinted background
          // running down the outside of every "Passes" row, level with the arrival
          // and departure times — the tint read as a band in the middle of the row
          // instead of a full-width one.
          //
          // WHY EVERY OTHER TEST IN THIS FILE MISSED IT. They use [harness], which
          // hosts the sliver bare. The gap came from the HOST: the real screen
          // wrapped the timeline in `SliverPadding(left: 10, right: 6)`, so the row
          // box — and with it the row's background fill — was 16px narrower than the
          // screen, while the times inside still sat at the box edges. Nothing about
          // the row itself was wrong, which is why row-relative assertions all
          // passed. The inset now lives inside the row
          // ([RailMetrics.trackInsetLeft]) and the row is full-bleed.
          //
          // So this uses [realisticHarness] — the one that mirrors the screen — and
          // checks two independent things:
          //
          //  1. LAYOUT: the row box spans the whole viewport. Cheap, and it names
          //     the cause directly if a padding ancestor ever comes back.
          //  2. PIXELS: the first and last device-pixel columns of the surface
          //     carry the same tint as the row's interior. That is the assertion
          //     the eye is making, and it also covers a tint that is merely
          //     narrowed rather than fully inset.
          //
          // AND IT CHECKS THE DOWNWARD BLEED SURVIVED AT THE EDGES. The horizontal
          // fix must not cost the vertical one: the last block re-runs the
          // consecutive-tint seam check in the outermost pixel column, so a
          // full-width tint that abuts instead of overlapping still fails.
          final controller = ScrollController();
          addTearDown(controller.dispose);

          useSurface(tester, dpr);
          await tester.pumpWidget(realisticHarness(
            ready(route()),
            controller,
            brightness: brightness,
          ));
          await pumpFrames(tester);
          await expandAllRuns(tester);

          const viewW = 420.0;
          final rows = passRowRects(tester)
              .where((r) => r.top >= 0 && r.bottom <= 1400)
              .toList();
          expect(rows, isNotEmpty,
              reason: 'no pass-through row is fully on screen to measure');

          for (final r in rows) {
            expect(r.left, 0,
                reason: 'a pass row must start at the screen edge — an ancestor '
                    'is insetting the row box, so its tint cannot reach the left '
                    'edge (row top ${r.top.toStringAsFixed(2)})');
            expect(r.right, viewW,
                reason: 'a pass row must end at the screen edge — an ancestor is '
                    'insetting the row box, so its tint cannot reach the right '
                    'edge (row top ${r.top.toStringAsFixed(2)})');
          }

          final shot = await Shot.capture(tester, dpr);
          // Text-free reference inside the row: the gutter, clear of the bar
          // (half-width 5) and the dot (half-width ~7).
          final refX = barCentreX(tester) - 16;

          final lastX = () {
            // THE LAST RASTER COLUMN IS NOT ALWAYS INSIDE THE SURFACE. At a
            // fractional ratio the surface is a fractional number of device
            // pixels wide — 420 logical at 2.625 is 1102.5 — so `toImage` returns
            // 1103 columns and the final one straddles the edge: half of it is
            // paint, half of it never existed. It measured 36–46 levels off the
            // tint, which is a rasterisation artifact, not a gap. Sample the last
            // column that is wholly inside instead.
            final fullyInside = (viewW * dpr).floor() - 1;
            return fullyInside < shot.width - 1 ? fullyInside : shot.width - 1;
          }();
          final leftStripEnd = ((RailMetrics.trackInsetLeft - 1) * dpr).floor();
          final rightStripStart =
              ((viewW - RailMetrics.trackInsetRight + 1) * dpr).ceil();

          for (final r in rows) {
            // TWO LINES, BOTH CLEAR OF THE TIME TEXT, AND THAT IS NOT ARBITRARY.
            //
            // A row's scheduled-time text sits in a single band roughly 9–23px
            // below the row top, and under the test font it is far wider than
            // under a real one: flutter_test renders every glyph as a solid box
            // one em wide, so `6:00 AM` at 13.5px measures ~95px in a 66px column
            // and — by design, the column sets `overflow: TextOverflow.visible`
            // so a time never wraps — paints straight out of both ends of the
            // column, into the gutter on the left and past the row's content edge
            // on the right. Sampling inside that band measures the test font, not
            // the tint. Above and below it, the full width of the row is
            // background.
            for (final ly in <double>[r.top + 3, r.bottom - 3]) {
              final dy = (ly * dpr).round();
              final interior = shot.rgbAt(refX, ly);

              for (final dx in <int>[
                for (var x = 0; x <= leftStripEnd; x++) x,
                for (var x = rightStripStart; x <= lastX; x++) x,
              ]) {
                final px = shot.rgbAtDevice(dx, dy);
                final side = dx <= leftStripEnd ? 'LEFT' : 'RIGHT';
                final where = 'device x=$dx (logical '
                    '${(dx / dpr).toStringAsFixed(2)}), row top '
                    '${r.top.toStringAsFixed(2)}';

                // NOT VACUOUS: the same column sampled above the list, where
                // nothing but the backdrop paints. If the strip were still
                // untinted these two would be identical, which is exactly the
                // reported bug.
                final bare = shot.rgbAtDevice(dx, (5 * dpr).round());
                expect(channelDelta(px, bare),
                    greaterThanOrEqualTo(kMinRowTintStep),
                    reason: 'untinted strip on the $side — $where reads as bare '
                        'background: $px against $bare');

                // And it is the row's own tint, not merely something non-bare.
                expect(channelDelta(px, interior), lessThanOrEqualTo(kMaxTintSeam),
                    reason: 'the $side edge is a different colour from the row '
                        'interior — $where, got $px against $interior');
              }
            }
          }

          // The downward bleed, measured in the outermost columns rather than the
          // gutter: a boundary between two tinted rows must be solid there too.
          final all = passRowRects(tester);
          var boundaries = 0;
          for (var i = 0; i + 1 < all.length; i++) {
            final a = all[i];
            final b = all[i + 1];
            if ((b.top - a.bottom).abs() > 0.6) continue;
            if (a.bottom - 4 < 0 || b.top + 1 > 1400) continue;
            boundaries++;

            for (final dx in <int>[0, lastX]) {
              final reference = shot.rgbAtDevice(dx, ((a.bottom - 4) * dpr).round());
              final lo = ((a.bottom - 1) * dpr).floor();
              final hi = ((a.bottom + 1) * dpr).ceil();
              for (var dy = lo; dy <= hi; dy++) {
                expect(channelDelta(shot.rgbAtDevice(dx, dy), reference),
                    lessThanOrEqualTo(kMaxTintSeam),
                    reason: 'seam at the ${dx == 0 ? "left" : "right"} screen '
                        'edge between pass rows $i and ${i + 1}, device y=$dy — '
                        'the horizontal fix cost the downward bleed');
              }
            }
          }
          expect(boundaries, greaterThanOrEqualTo(1),
              reason: 'no adjacent pair of tinted rows was on screen, so the '
                  'edge-seam half of this test proved nothing');
        });

        testWidgets(
            'the rail survives a fractional scroll offset in the real host',
            (tester) async {
          // Closest thing to what the user actually sees. See
          // [realisticHarness]: fractional-height slivers above the track, and
          // the list scrolled to a fractional offset — so no row boundary lands
          // on a whole device pixel.
          final controller = ScrollController();
          addTearDown(controller.dispose);

          useSurface(tester, dpr);
          await tester.pumpWidget(realisticHarness(
            ready(route()),
            controller,
            brightness: brightness,
          ));
          await pumpFrames(tester);
          await expandAllRuns(tester);

          // Deliberately ugly offsets, including ones that are not a whole
          // number of device pixels at any of the ratios under test.
          for (final offset in <double>[0, 17.3, 63.87, 100.5]) {
            controller.jumpTo(offset);
            await pumpFrames(tester);

            final shot = await Shot.capture(tester, dpr);
            final cx = barCentreX(tester);
            final skip = markerBands(tester);

            // Scan only rows actually on screen: the rail legitimately stops at
            // the origin and terminus dots, and rows scrolled out of the
            // viewport paint nothing.
            for (final r in passRowRects(tester)) {
              if (r.top < 0 || r.bottom > 1400) continue;
              expect(
                  scanRail(shot, cx, r.top + 0.5, r.bottom - 0.5, brightness,
                      skip: skip),
                  isEmpty,
                  reason: 'rail broken inside a pass row at scroll offset '
                      '$offset (row top ${r.top.toStringAsFixed(2)})');
              // And the boundary itself, which is where a seam lives.
              expect(
                  scanRail(shot, cx, r.top - 0.5, r.top + 0.5, brightness,
                      skip: skip),
                  isEmpty,
                  reason: 'rail broken AT the top boundary of a pass row at '
                      'scroll offset $offset (y ${r.top.toStringAsFixed(2)})');
            }
          }
        });
      });
    }
  }
}
