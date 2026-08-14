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

    // Butt ends, not rounded: consecutive rows must read as one continuous rail
    // down the whole route. They overlap by [seamBleed] rather than abutting
    // exactly, because exact abutment on fractional row heights antialiases into
    // a visible hairline — see [seamBleed].
    canvas.drawRect(
      Rect.fromLTRB(cx - half, top, cx + half, bottom),
      Paint()..color = barColor,
    );
  }

  @override
  bool shouldRepaint(RailTrackPainter old) {
    return old.barColor != barColor ||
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
  });

  final double startY;
  final double? endY;

  @override
  Widget build(BuildContext context) {
    return ExcludeSemantics(
      child: CustomPaint(
        painter: RailTrackPainter(
          barColor: context.glass.railBar,
          startY: startY,
          endY: endY,
        ),
        child: const SizedBox.expand(),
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
    final d = minor ? RailMetrics.dotSize * 0.68 : RailMetrics.dotSize;
    return ExcludeSemantics(
      child: Container(
        width: d,
        height: d,
        decoration: BoxDecoration(
          color: context.glass.railDot,
          shape: BoxShape.circle,
        ),
      ),
    );
  }
}
