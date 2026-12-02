import 'package:flutter/material.dart';

import '../../theme/glass_theme.dart';
import 'rail_track_layout.dart';

/// Paints one row's slice of the track: a single solid vertical bar.
///
/// HISTORY, BECAUSE THIS ELEMENT HAS CHANGED THREE TIMES. It began as two rails
/// with constant-pitch ties, first violet then amber, with three colour states
/// for passed / active / upcoming. That became a single flat bar. The bar was then
/// removed entirely in favour of floating dots. It is now restored — see design.md
/// section 2 for the full sequence.
///
/// ONE FLAT COLOUR, DELIBERATELY. [segmentState] is still threaded through the
/// layout model and every caller, but it does NOT affect painting. Progress is
/// carried by the dual scheduled/actual time columns either side of each row,
/// which state it far more precisely than a track tint can; two systems competing
/// to express the same thing is exactly why the amber ladder never read clearly.
/// Do not reintroduce per-state colouring here.
///
/// CHEAP BY CONSTRUCTION. A single `drawRect` with no `saveLayer`, no blur and no
/// `BackdropFilter`, and a [shouldRepaint] that only returns true when the colour
/// or the slice bounds actually change. It does not repaint per scroll frame and
/// is unrelated to the blur costs addressed in `theme/glass_quality.dart`.
class RailTrackPainter extends CustomPainter {
  const RailTrackPainter({
    required this.barColor,
    this.startY = 0,
    this.endY,
  });

  /// `context.glass.railBar`. Passed in because a [CustomPainter] has no
  /// [BuildContext] to resolve a theme from.
  final Color barColor;

  /// Top of the painted slice. The origin row passes
  /// [RailMetrics.pipCenterY] — there is no track above the first station.
  final double startY;

  /// Bottom of the painted slice, defaulting to the row height. The terminus row
  /// passes [RailMetrics.pipCenterY] — no track past the last station.
  final double? endY;

  /// Overlap added to any end of a slice that runs to its row's edge.
  ///
  /// WHY AN OVERLAP AND NOT EXACT ABUTMENT. Row heights are the proportional
  /// distance spacing, so they are fractional — a row is 40.7px, not 41. Two
  /// slices meeting at a fractional y each antialias against the background over
  /// the shared boundary, and two half-covered pixels do not add back to one
  /// solid one: the result is a hairline of blended colour that reads as a gap in
  /// the rail, repeating at every row edge down the whole route.
  ///
  /// A whole logical pixel of overlap puts the join safely inside solid paint at
  /// any device pixel ratio. Safe to overlap because [barColor] is fully opaque
  /// in both themes (`0xFF255C7E` / `0xFF2F6E92`), so the doubled band is
  /// indistinguishable from single coverage — with a translucent bar this would
  /// have to snap to device pixels instead.
  ///
  /// APPLIED AT BOTH ENDS, not just the bottom. It was bottom-only, which relied
  /// on every row painting after its predecessor and nothing painting over that
  /// 1px band in between. Pass-through station rows broke exactly that assumption:
  /// they carry an opaque background across their full height, which erased the
  /// previous row's downward bleed before the rail could benefit from it. Bleeding
  /// upward as well means each slice covers its own top join, so a row can no
  /// longer be cut off from the one above it by anything a neighbour paints.
  ///
  /// Suppressed on an end that has an EXPLICIT bound: [startY] on the origin row
  /// and [endY] on the terminus mark the real ends of the route, and must stop
  /// dead at the dot rather than bleed past it.
  static const double seamBleed = 1.0;

  @override
  void paint(Canvas canvas, Size size) {
    // Degeneracy is judged on the REAL bounds, before any bleed: a zero-height
    // slice must paint nothing at all, and must not be resurrected into a
    // hairline by the overlap below.
    final realTop = startY;
    final realBottom = endY ?? size.height;
    if (realBottom - realTop <= 0) return;

    // startY == 0 / endY == null both mean "this slice runs to the row boundary
    // because another row continues there", which is precisely where a seam needs
    // covering. An explicit value means a route end — see [seamBleed].
    final top = startY == 0 ? realTop - seamBleed : realTop;
    final bottom = endY == null ? realBottom + seamBleed : realBottom;

    final cx = size.width / 2;
    final half = RailMetrics.barWidth / 2;
    final rect = Rect.fromLTRB(cx - half, top, cx + half, bottom);
    final isLightBar = barColor.computeLuminance() > 0.14;

    // Butt ends, not rounded: consecutive rows must read as one continuous rail
    // down the whole route. They overlap by [seamBleed] rather than abutting
    // exactly, because exact abutment on fractional row heights antialiases into
    // a visible hairline — see [seamBleed].
    //
    // Paint a single rect with `paint.color = barColor` and a horizontal steel
    // twin-rail gradient shader so the track shows crisp metallic outer rails
    // framing a deep recessed sleeper channel while preserving unit/seam tests.
    final railShader = LinearGradient(
      begin: Alignment.centerLeft,
      end: Alignment.centerRight,
      colors: isLightBar
          ? const [
              Color(0xFF1F4F6E),
              Color(0xFF4C91BC),
              Color(0xFF286082),
              Color(0xFF1A4663),
              Color(0xFF286082),
              Color(0xFF4C91BC),
              Color(0xFF1F4F6E),
            ]
          : const [
              Color(0xFF1E4C6A),
              Color(0xFF6CB7E5),
              Color(0xFF24597B),
              Color(0xFF1A4666),
              Color(0xFF24597B),
              Color(0xFF6CB7E5),
              Color(0xFF1E4C6A),
            ],
      stops: const [0.0, 0.17, 0.32, 0.5, 0.68, 0.83, 1.0],
    ).createShader(rect);

    canvas.drawRect(
      rect,
      Paint()
        ..color = barColor
        ..shader = railShader,
    );
  }

  @override
  bool shouldRepaint(RailTrackPainter old) {
    return old.barColor != barColor ||
        old.startY != startY ||
        old.endY != endY;
  }
}

/// Subtle track-space horizontal railway sleepers painted inside the recessed
/// center channel between the twin metallic rails.
class _RailTieOverlayPainter extends CustomPainter {
  const _RailTieOverlayPainter({
    required this.tieColor,
    required this.rowTop,
    required this.startY,
    this.endY,
  });

  final Color tieColor;
  final double rowTop;
  final double startY;
  final double? endY;

  static const double _pitch = 10.0;
  static const double _tieHeight = 2.0;

  @override
  void paint(Canvas canvas, Size size) {
    final realTop = startY;
    final realBottom = endY ?? size.height;
    if (realBottom - realTop <= 0) return;

    final top = startY == 0 ? realTop - RailTrackPainter.seamBleed : realTop;
    final bottom =
        endY == null ? realBottom + RailTrackPainter.seamBleed : realBottom;

    final cx = size.width / 2;
    const channelHalf = 2.1;
    final tiePaint = Paint()..color = tieColor;

    canvas.save();
    canvas.clipRect(
      Rect.fromLTRB(cx - channelHalf, top, cx + channelHalf, bottom),
    );

    final firstTrackY = ((rowTop + top) / _pitch).floorToDouble() * _pitch;
    for (var gy = firstTrackY; gy <= rowTop + bottom + _pitch; gy += _pitch) {
      final ly = gy - rowTop;
      canvas.drawRect(
        Rect.fromLTRB(
          cx - channelHalf,
          ly - _tieHeight / 2,
          cx + channelHalf,
          ly + _tieHeight / 2,
        ),
        tiePaint,
      );
    }

    canvas.restore();
  }

  @override
  bool shouldRepaint(_RailTieOverlayPainter old) {
    return old.tieColor != tieColor ||
        old.rowTop != rowTop ||
        old.startY != startY ||
        old.endY != endY;
  }
}

/// The decorative track bar for one row, resolved against the active palette and
/// kept out of the semantics tree.
///
/// The bar and dots carry no meaning a screen reader can use — the station rows
/// carry the labels, and the times carry the delay information — so the paint is
/// wrapped in [ExcludeSemantics] (Requirement 11.3).
class RailTrackPaint extends StatelessWidget {
  const RailTrackPaint({
    super.key,
    this.startY = 0,
    this.endY,
    this.rowTop = 0,
  });

  final double startY;
  final double? endY;
  final double rowTop;

  @override
  Widget build(BuildContext context) {
    final barColor = context.glass.railBar;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final tieColor = isDark
        ? const Color(0xFF397DA7)
        : const Color(0xFF3B7CA5);
    return ExcludeSemantics(
      child: Stack(
        fit: StackFit.expand,
        children: [
          CustomPaint(
            painter: RailTrackPainter(
              barColor: barColor,
              startY: startY,
              endY: endY,
            ),
          ),
          CustomPaint(
            painter: _RailTieOverlayPainter(
              tieColor: tieColor,
              rowTop: rowTop,
              startY: startY,
              endY: endY,
            ),
          ),
        ],
      ),
    );
  }
}

/// The filled circle marking a station on the bar.
///
/// One appearance for every station. Progress is not encoded here — see the
/// class comment on [RailTrackPainter].
class RailStationDot extends StatelessWidget {
  const RailStationDot({super.key, this.minor = false});

  /// A pass-through point or brief halt revealed out of a collapsed gap: drawn
  /// smaller so significant stops stay the visual anchors, but in the same
  /// colour.
  final bool minor;

  @override
  Widget build(BuildContext context) {
    final g = context.glass;
    final d = minor ? RailMetrics.dotSize * 0.68 : RailMetrics.dotSize;
    return ExcludeSemantics(
      child: Container(
        width: d,
        height: d,
        decoration: BoxDecoration(
          color: g.railDot,
          shape: BoxShape.circle,
          border: minor
              ? null
              : Border.all(
                  color: g.railBar,
                  width: 1.8,
                ),
          boxShadow: minor
              ? null
              : [
                  BoxShadow(
                    color: g.railDot.withValues(alpha: 0.45),
                    blurRadius: 6,
                  ),
                ],
        ),
        child: minor
            ? null
            : Center(
                child: Container(
                  width: d * 0.34,
                  height: d * 0.34,
                  decoration: BoxDecoration(
                    color: g.isDark ? Colors.white : g.railDot,
                    shape: BoxShape.circle,
                  ),
                ),
              ),
      ),
    );
  }
}
