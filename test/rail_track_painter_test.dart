// Rendering tests for the solid-bar RailTrackPainter, plus the timing-verdict
// logic that replaced the track's colour states.
//
// This file previously asserted a two-rail tie ladder with three colour states.
// That design was reversed: the bar is one flat colour and the dual time columns
// carry the timing signal. The bar itself was then removed for a spell and these
// geometry tests deleted with it; both are restored — design.md section 2 has the
// sequence. The verdict tests below remain the important half: a wrong threshold
// silently mislabels a late train as on time.
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:my_train/models/station_live_status.dart';
import 'package:my_train/theme/glass_theme.dart';
import 'package:my_train/widgets/rail_track/rail_track_layout.dart';
import 'package:my_train/widgets/rail_track/rail_track_painter.dart';

class RecordingCanvas implements Canvas {
  final List<({Rect rect, Color color})> rects = [];

  @override
  void drawRect(ui.Rect rect, Paint paint) =>
      rects.add((rect: rect, color: paint.color));

  @override
  dynamic noSuchMethod(Invocation invocation) => null;
}

RecordingCanvas paintSlice({
  double height = 110,
  double startY = 0,
  double? endY,
  GlassTheme theme = GlassTheme.dark,
}) {
  final canvas = RecordingCanvas();
  RailTrackPainter(
    barColor: theme.railBar,
    startY: startY,
    endY: endY,
  ).paint(canvas, Size(RailMetrics.gutterWidth, height));
  return canvas;
}

String hex(Color c) => '#'
    '${(c.r * 255).round().toRadixString(16).padLeft(2, '0')}'
    '${(c.g * 255).round().toRadixString(16).padLeft(2, '0')}'
    '${(c.b * 255).round().toRadixString(16).padLeft(2, '0')}'
    .toUpperCase();

StationLegStatus leg({
  DateTime? scheduled,
  DateTime? actual,
  String rawDelay = '',
}) =>
    StationLegStatus(scheduled: scheduled, actual: actual, rawDelay: rawDelay);

DateTime at(int h, int m) => DateTime(2026, 7, 20, h, m);

void main() {
  group('solid bar geometry', () {
    test('one filled rect, centred, of barWidth', () {
      final c = paintSlice();
      expect(c.rects.length, 1,
          reason: 'the bar is a single rect, not a ladder');

      final r = c.rects.single.rect;
      expect(r.width, RailMetrics.barWidth);
      expect(r.center.dx, RailMetrics.gutterWidth / 2);
      // Extends one pixel past the row at BOTH ends so each join with a
      // neighbouring slice lands inside solid paint — see
      // RailTrackPainter.seamBleed.
      expect(r.top, -RailTrackPainter.seamBleed);
      expect(r.bottom, 110 + RailTrackPainter.seamBleed);
    });

    test('consecutive slices OVERLAP AT BOTH ENDS, so no seam can appear', () {
      // CONTRACT CHANGED DELIBERATELY, TWICE.
      //
      // First change: this used to assert the slices abut exactly (a.bottom ==
      // 90, b.top == 0), which they did in logical space — and the seam still
      // showed on device. Row heights are the proportional distance spacing, so
      // they are fractional (40.7px, not 41). Two slices meeting at a fractional
      // y each antialias against the background over the shared device pixel, and
      // two partial coverages do not composite back to full: a 0.1/0.9 split
      // leaves that pixel ~91% painted, i.e. a faint dark hairline, repeated at
      // every row boundary down the route. Logical abutment was necessary but not
      // sufficient, so a 1px bleed was added to the BOTTOM of each slice.
      //
      // Second change (this one): the bleed is now at BOTH ends. Bottom-only
      // relied on nothing painting over that overlap band afterwards, and
      // pass-through station rows did exactly that — they carry an opaque row
      // tint across their full height, and rows paint in sliver index order, so a
      // "Passes" row erased its predecessor's downward bleed and the rail broke
      // above every non-stop station. A slice that also bleeds upward covers its
      // own top join and cannot be cut off by a neighbour's background.
      //
      // These unit tests record logical rects and so cannot observe the
      // rasterisation; that is exactly why the old contract looked satisfied.
      final a = paintSlice(height: 90).rects.single.rect;
      final b = paintSlice(height: 70).rects.single.rect;

      expect(a.bottom, greaterThan(90),
          reason: 'the slice must reach past its row edge, not stop on it');
      expect(a.bottom, 90 + RailTrackPainter.seamBleed);

      expect(b.top, lessThan(0),
          reason: 'the slice must reach back past its row top, not stop on it');
      expect(b.top, -RailTrackPainter.seamBleed);

      // The pair overlaps: b starts before a ends, in a's coordinate space.
      expect(a.bottom - 90, greaterThan(b.top),
          reason: 'the two bleeds must not leave a gap between them');
    });

    test('an explicit startY is exact — the origin does not bleed upward', () {
      // Mirror of the terminus case below. The overlap exists to hide a join with
      // a PRECEDING slice; the origin has none, so bleeding there would draw
      // track above the first station dot.
      final first =
          paintSlice(startY: RailMetrics.pipCenterY).rects.single.rect;
      expect(first.top, RailMetrics.pipCenterY,
          reason: 'no seamBleed may be subtracted when startY is given');
    });

    test('the origin and terminus stop the bar at the dot', () {
      final first =
          paintSlice(startY: RailMetrics.pipCenterY).rects.single.rect;
      expect(first.top, RailMetrics.pipCenterY);

      final last = paintSlice(endY: RailMetrics.pipCenterY).rects.single.rect;
      expect(last.bottom, RailMetrics.pipCenterY);
    });

    test('an explicit endY is exact — the terminus does not bleed', () {
      // The seam overlap exists to hide a join with a FOLLOWING slice. The
      // terminus has none, so bleeding there would draw track past the final
      // station dot, which is the one place the bar must visibly stop.
      final last = paintSlice(endY: RailMetrics.pipCenterY).rects.single.rect;
      expect(last.bottom, RailMetrics.pipCenterY,
          reason: 'no seamBleed may be added when endY is given');
    });

    test('a zero-height slice paints nothing rather than a hairline', () {
      expect(paintSlice(height: 0).rects, isEmpty);
      expect(paintSlice(startY: 40, endY: 40).rects, isEmpty);
    });

    test('one flat colour — no passed/active/upcoming variation', () {
      // The painter takes no state parameter at all. This test exists to fail
      // loudly if per-state colouring is ever reintroduced here rather than in
      // the time columns.
      final colour = paintSlice().rects.single.color;
      expect(hex(colour), hex(GlassTheme.dark.railBar));
      expect(hex(GlassTheme.dark.railBar), '#255C7E');
      expect(hex(GlassTheme.light.railBar), '#2F6E92');
    });

    test('dots are lighter than the bar in dark, darker in light', () {
      double lum(Color c) => 0.2126 * c.r + 0.7152 * c.g + 0.0722 * c.b;
      expect(lum(GlassTheme.dark.railDot),
          greaterThan(lum(GlassTheme.dark.railBar)));
      expect(lum(GlassTheme.light.railDot),
          lessThan(lum(GlassTheme.light.railBar)));
    });
  });

  group('the 5-minute threshold', () {
    test('the constant is 5, and it is the boundary', () {
      expect(kDelayThresholdMinutes, 5);
    });

    test('4 minutes late is still green, 5 is red', () {
      // The exact boundary. Off-by-one here mislabels trains either way.
      final four = leg(scheduled: at(10, 0), actual: at(10, 4));
      final five = leg(scheduled: at(10, 0), actual: at(10, 5));

      expect(verdictFor(four, actualObserved: true), TimingVerdict.onTime);
      expect(verdictFor(five, actualObserved: true), TimingVerdict.delayed);
    });

    test('early and exactly on time are green', () {
      expect(
        verdictFor(leg(scheduled: at(10, 0), actual: at(10, 0)),
            actualObserved: true),
        TimingVerdict.onTime,
      );
      expect(
        verdictFor(leg(scheduled: at(10, 0), actual: at(9, 52)),
            actualObserved: true),
        TimingVerdict.onTime,
      );
    });

    test('a big delay is red', () {
      expect(
        verdictFor(leg(scheduled: at(10, 0), actual: at(11, 17)),
            actualObserved: true),
        TimingVerdict.delayed,
      );
    });

    test('computed times win over a contradicting label', () {
      // The colour must never contradict the two numbers printed beside it, so
      // the times are authoritative whenever both parse.
      final contradiction = leg(
        scheduled: at(10, 0),
        actual: at(10, 30),
        rawDelay: 'On Time',
      );
      expect(verdictFor(contradiction, actualObserved: true),
          TimingVerdict.delayed);
    });

    test('the label is the fallback when the actual will not parse', () {
      expect(
        verdictFor(leg(scheduled: at(10, 0), rawDelay: '15 Min Late'),
            actualObserved: true),
        TimingVerdict.delayed,
      );
      expect(
        verdictFor(leg(scheduled: at(10, 0), rawDelay: 'On Time'),
            actualObserved: true),
        TimingVerdict.onTime,
      );
      expect(
        verdictFor(leg(scheduled: at(10, 0), rawDelay: '3 Min Late'),
            actualObserved: true),
        TimingVerdict.onTime,
        reason: 'the threshold applies to the label path too',
      );
    });

    test('nothing to go on yields unknown, not a green guess', () {
      expect(verdictFor(leg(scheduled: at(10, 0)), actualObserved: true),
          TimingVerdict.unknown);
      expect(verdictFor(const StationLegStatus(), actualObserved: true),
          TimingVerdict.unknown);
    });

    test('an overnight crossing is not read as 23 hours late', () {
      // 23:50 scheduled, 00:05 actual the next day: 15 min late, not -1425.
      final overnight = StationLegStatus(
        scheduled: DateTime(2026, 7, 20, 23, 50),
        actual: DateTime(2026, 7, 21, 0, 5),
      );
      expect(overnight.delayMinutes, 15);
      expect(verdictFor(overnight, actualObserved: true),
          TimingVerdict.delayed);
    });
  });

  group('upcoming stations stay silent (constraint D2b)', () {
    test('an unobserved actual is never given a verdict', () {
      // Even with a perfectly parseable pair, an upcoming station gets no
      // colour — RailKit does not document what `actual` means before arrival.
      final looksOnTime = leg(scheduled: at(10, 0), actual: at(10, 0));
      expect(verdictFor(looksOnTime, actualObserved: false),
          TimingVerdict.unknown);

      final looksLate = leg(scheduled: at(10, 0), actual: at(10, 40));
      expect(verdictFor(looksLate, actualObserved: false),
          TimingVerdict.unknown);
    });

    test('only passed and current count as observed', () {
      expect(StationLiveStage.passed.actualIsObserved, isTrue);
      expect(StationLiveStage.current.actualIsObserved, isTrue);
      expect(StationLiveStage.upcoming.actualIsObserved, isFalse);
      expect(StationLiveStage.unreported.actualIsObserved, isFalse);
    });

    test('an unreported station cannot show an actual', () {
      const s = StationLiveStatus.unreported('ABCD');
      expect(s.canShowActual, isFalse);
      expect(s.stage, StationLiveStage.unreported);
    });
  });

  group('delay label parsing', () {
    test('reads the minute count out of RailKit prose', () {
      expect(leg(rawDelay: '15 Min Late').delayMinutesFromLabel, 15);
      expect(leg(rawDelay: '1 Min Late').delayMinutesFromLabel, 1);
      expect(leg(rawDelay: '120 Min Late').delayMinutesFromLabel, 120);
    });

    test('On Time is zero, not null', () {
      expect(leg(rawDelay: 'On Time').delayMinutesFromLabel, 0);
      expect(leg(rawDelay: 'on time').delayMinutesFromLabel, 0);
    });

    test('empty and unparseable yield null so the caller can stay silent', () {
      expect(leg(rawDelay: '').delayMinutesFromLabel, isNull);
      expect(leg(rawDelay: 'Rescheduled').delayMinutesFromLabel, isNull);
    });
  });
}
