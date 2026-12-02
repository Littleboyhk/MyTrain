import 'package:flutter/material.dart';

import '../../theme/app_theme.dart';
import '../../theme/glass_theme.dart';
import 'rail_track_layout.dart';
import 'rail_track_painter.dart';
import 'train_marker.dart';

/// The inert stand-in for a run of collapsed stations.
///
/// The row's height is the *real* proportional distance the hidden stations span
/// (floored at the 44px tap target), so collapsing stops hides rows without
/// shortening the journey — the empty stretch stays as tall as the kilometres it
/// covers.
///
/// The track runs through this row at full height exactly as it does through a
/// station row, but nothing else is drawn: no pill, no label, no dot. A collapsed
/// run reads as an unbroken stretch of track with no stops marked on it, which is
/// what it is.
///
/// NOT INTERACTIVE, DELIBERATELY. This row used to be the tap target that expanded
/// the run, with a hover highlight and a click cursor as its only affordance. On a
/// pointer device that highlight was an ~18%-white rounded rectangle with nothing
/// inside it, sitting between two stations: it read as a card that had failed to
/// load rather than as a control, and was reported as a stray widget. Expanding is
/// owned entirely by the station row above now — its "+N" cue is visible at rest,
/// and its whole surface is the trigger. See [RailStationRow.onToggleLocals].
///
/// ITS SCREEN-READER LABEL MOVED WITH THE GESTURE. This row announced
/// "passes N stations, expand to show them on the track". The owning station row
/// now carries that, including the passes-versus-stops wording, via
/// `RailStationItem.hiddenArePassThrough` — so nothing about the run became
/// unreachable when this row went silent.
class RailGapRow extends StatelessWidget {
  const RailGapRow({
    super.key,
    required this.segmentState,
    this.rowTop = 0,
    this.height = RailMetrics.gapRowHeight,
    this.markerOffset,
    this.markerStationName = '',
    this.markerArrived = false,
  });

  /// This row's offset from the top of the track.
  ///
  /// Not used for painting the bar: it is a flat colour, so unlike the old tie
  /// ladder there is no phase to carry across the gap. It IS used to place the
  /// train marker, which this row can own — see [markerOffset].
  final double rowTop;

  final TrackSegmentState segmentState;

  /// From the layout model: the distance the hidden run really covers.
  final double height;

  /// Animated marker position in track space, or null when no marker is drawn.
  ///
  /// A COLLAPSED RUN REALLY DOES GET HANDED THE MARKER, ROUTINELY. Ownership is
  /// by the marker's bottom edge ([TrainMarkerSlot.localYFor]), so the row that
  /// the layout anchored the train to passes it down whenever the ring's bottom
  /// edge clears that row — and the row below the train's own row is very often
  /// exactly this one, because the station the train just left is force-revealed
  /// out of a collapsed run and the rest of that run stays folded here.
  ///
  /// This row had no marker code at all, so in that case nothing on screen drew
  /// the train while the layout still reported a position. That is the whole
  /// reason these three parameters exist.
  final Animation<double>? markerOffset;

  final String markerStationName;
  final bool markerArrived;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      // Must stay exactly RailItem.height: RailTrackLayout.offsetOfItem computes
      // every scroll offset analytically from the declared heights, so a row that
      // renders taller or shorter than it declared sends auto-scroll and the
      // locator pill to the wrong place.
      height: height,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          // UNCHANGED WHEN THE TAP WENT AWAY, AND ON PURPOSE. The rail's
          // continuity across this row is the shared gutter origin plus
          // RailTrackPainter.seamBleed; none of that was part of the affordance,
          // so none of it moved.
          //
          // Inset by the shared gutter origin, exactly as the station row is: this
          // row has no time columns of its own, but the gutter it continues has to
          // line up with theirs or the route shows two bars.
          Positioned(
            left: RailMetrics.gutterLeft(context),
            top: 0,
            bottom: 0,
            width: RailMetrics.gutterWidth,
            child: Stack(
              clipBehavior: Clip.none,
              children: [
                Positioned.fill(child: RailTrackPaint(rowTop: rowTop)),
                TrainMarkerSlot(
                  offset: markerOffset,
                  rowTop: rowTop,
                  rowHeight: height,
                  stationName: markerStationName,
                  arrived: markerArrived,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Marks the point where the journey crosses into a later day.
///
/// The label is relative on purpose. Both route mappers anchor day 1 to the
/// start of *today*, so for a train that departed yesterday an absolute date
/// would simply be wrong; a relative counter is exactly as precise as the data
/// behind it.
class RailDayDividerRow extends StatelessWidget {
  const RailDayDividerRow({
    super.key,
    required this.dayNumber,
    required this.segmentState,
    this.rowTop = 0,
    this.height = RailMetrics.dayDividerHeight,
    this.markerOffset,
    this.markerStationName = '',
    this.markerArrived = false,
  });

  final int dayNumber;
  final TrackSegmentState segmentState;

  /// Offset from the top of the track. Not used for painting the bar — it is a
  /// flat colour with no phase to align — but it does place the train marker,
  /// which this row can own; see [RailGapRow.markerOffset].
  final double rowTop;

  final double height;

  /// Animated marker position in track space, or null when no marker is drawn.
  /// A train that is mid-segment across a midnight boundary hands its marker to
  /// this row, which — like [RailGapRow] — could not draw one.
  final Animation<double>? markerOffset;

  final String markerStationName;
  final bool markerArrived;

  @override
  Widget build(BuildContext context) {
    final g = context.glass;

    return SizedBox(
      height: height,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          // The track continues across a midnight boundary — the day changes,
          // the route does not. Inset to the shared gutter origin so it lines up
          // with the station rows above and below.
          Positioned(
            left: RailMetrics.gutterLeft(context),
            top: 0,
            bottom: 0,
            width: RailMetrics.gutterWidth,
            child: Stack(
              clipBehavior: Clip.none,
              children: [
                Positioned.fill(child: RailTrackPaint(rowTop: rowTop)),
                TrainMarkerSlot(
                  offset: markerOffset,
                  rowTop: rowTop,
                  rowHeight: height,
                  stationName: markerStationName,
                  arrived: markerArrived,
                ),
              ],
            ),
          ),
          Positioned(
            left: RailMetrics.contentLeft(context),
            // Clears the row's own content inset as well, now the row is
            // full-bleed — see [RailMetrics.trackInsetLeft].
            right: RailMetrics.trackInsetRight + 10,
            top: 0,
            bottom: 0,
            child: Row(
              children: [
                Text(
                  'DAY $dayNumber',
                  style: AppText.overline.copyWith(
                    fontSize: 9.5,
                    letterSpacing: 1.6,
                    color: g.textMuted,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Container(
                    height: 1,
                    color: g.border.withValues(alpha: 0.22),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
