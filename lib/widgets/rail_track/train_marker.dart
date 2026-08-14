import 'package:flutter/material.dart';

import '../../theme/app_colors.dart';
import '../../theme/glass_theme.dart';
import '../pulse_ring.dart';
import 'rail_track_layout.dart';

/// The live train riding the track.
///
/// Sits in the gutter at the train's last reported position. The idle pulse is
/// the existing [PulseRing] treatment, moved here off the current-station pip:
/// the train is now the thing on screen that is actually alive, and two
/// competing pings a row apart read as noise.
class TrainMarker extends StatelessWidget {
  const TrainMarker({
    super.key,
    required this.stationName,
    this.arrived = false,
  });

  /// The station the train is reported at, used for the semantic label.
  final String stationName;

  /// Terminal state: the train has reached its destination, so the idle
  /// animation stops and the marker reads as final rather than in transit.
  final bool arrived;

  /// Diameter of the solid core carrying the icon. Bumped from 26 in step with
  /// the larger gutter and gauge, so the train still sits astride the rails.
  static const double coreSize = 30;

  /// Diameter of the pulse field. Matches the gutter width so the ring is never
  /// clipped by the column it sits in.
  static const double ringSize = RailMetrics.gutterWidth;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      // Requirement 11.2: the marker is the one piece of track geometry that
      // carries meaning, so it is the one piece that is not excluded.
      label: arrived
          ? 'Train has arrived at $stationName'
          : 'Train currently at $stationName',
      child: SizedBox(
        width: ringSize,
        height: ringSize,
        child: Stack(
          alignment: Alignment.center,
          clipBehavior: Clip.none,
          children: [
            if (!arrived)
              const PulseRing(color: AppColors.accent, size: ringSize),
            _core(),
          ],
        ),
      ),
    );
  }

  Widget _core() {
    return Container(
      width: coreSize,
      height: coreSize,
      decoration: BoxDecoration(
        gradient: GlassTheme.accent,
        shape: BoxShape.circle,
        // A solid rim on arrival, a soft translucent one in transit: the state
        // is legible without relying on the pulse having been noticed, and
        // without relying on hue (Requirement 11.5).
        border: Border.all(
          color: arrived
              ? Colors.white
              : Colors.white.withValues(alpha: 0.28),
          width: arrived ? 2.5 : 1.5,
        ),
        boxShadow: AppColors.glow(
          AppColors.accent,
          opacity: arrived ? 0.55 : 0.75,
          blur: arrived ? 10 : 16,
        ),
      ),
      child: Center(
        child: Icon(
          arrived ? Icons.flag_rounded : Icons.train_rounded,
          size: 17,
          color: Colors.white,
        ),
      ),
    );
  }
}

/// The marker layer for ONE row's gutter: draws the train if — and only if —
/// this row owns it.
///
/// EVERY ROW TYPE MUST INCLUDE THIS, AND THAT IS THE WHOLE POINT.
///
/// Ownership is decided by the marker's BOTTOM edge (see [localYFor]), which
/// means the row the layout model anchored the marker to frequently hands it to
/// the row BELOW. For a long time only [RailStationRow] could draw a marker at
/// all, so whenever that next row was a [RailGapRow] or a [RailDayDividerRow]
/// the handoff went into a row with no marker code and the train icon vanished
/// from the screen — while [RailTrackLayout.trainOffset] kept reporting a
/// perfectly good position, so the locator pill and auto-scroll still worked and
/// nothing logged a complaint.
///
/// That is why the rule and the widget live here together instead of inside the
/// station row: any row that paints a slice of track can be handed the marker,
/// so any row that paints a slice of track has to be able to draw it.
class TrainMarkerSlot extends StatelessWidget {
  const TrainMarkerSlot({
    super.key,
    required this.offset,
    required this.rowTop,
    required this.rowHeight,
    required this.stationName,
    required this.arrived,
    this.isTrackStart = false,
    this.isTrackEnd = false,
  });

  /// Animated marker position in track space (pixels from the top of the track).
  /// Null when no marker should be drawn anywhere.
  final Animation<double>? offset;

  /// This row's offset from the top of the track, from
  /// [RailTrackLayout.offsetOfItem].
  final double rowTop;

  /// The row's DECLARED height from the layout model — not its rendered height.
  /// The declared heights are what [RailTrackLayout.offsetOfItem] sums, so only
  /// they tile the track exactly, and only exact tiling guarantees that one row
  /// owns the marker.
  final double rowHeight;

  final String stationName;
  final bool arrived;

  /// This row starts the track (the origin), so it keeps a marker whose bottom
  /// edge falls above the track entirely.
  final bool isTrackStart;

  /// This row ends the track (the terminus), so it keeps a marker whose bottom
  /// edge falls past the end of the track — there is no following row to hand it
  /// to.
  final bool isTrackEnd;

  /// Where the marker sits in [rowTop]-relative space, or null when this row does
  /// not own it.
  ///
  /// OWNERSHIP IS BY THE MARKER'S BOTTOM EDGE, NOT ITS CENTRE.
  ///
  /// The marker is a [TrainMarker.ringSize] (44px) ring drawn inside ONE row's
  /// gutter, while rows are only 34–52px tall, so it almost always overflows the
  /// row that draws it. Rows are siblings in a SliverList and paint in index
  /// order, and every row paints an opaque track bar across its full height — so
  /// any part of the marker hanging BELOW its own row is painted over by the next
  /// row's bar. That is what sliced the icon in half.
  ///
  /// Owning by the bottom edge means the marker only ever overflows UPWARDS, into
  /// rows that have already painted, where later paint wins and the whole marker
  /// survives. Exactly one row can contain the bottom edge, so there is no
  /// double-draw either.
  static double? localYFor({
    required double markerOffset,
    required double rowTop,
    required double rowHeight,
    bool isTrackStart = false,
    bool isTrackEnd = false,
  }) {
    final localY = markerOffset - rowTop;
    final localBottom = localY + ringSizeHalf;
    final owns = (localBottom >= 0 && localBottom < rowHeight) ||
        (isTrackEnd && localBottom >= rowHeight) ||
        (isTrackStart && localBottom < 0);
    return owns ? localY : null;
  }

  static const double ringSizeHalf = TrainMarker.ringSize / 2;

  @override
  Widget build(BuildContext context) {
    final anim = offset;
    if (anim == null) return const SizedBox.shrink();

    // Scoped to the marker: a poll retargets this animation and repaints the
    // train, and the rest of the gutter — bar, dot, alarm badge — never rebuilds.
    return AnimatedBuilder(
      animation: anim,
      builder: (context, _) {
        final localY = localYFor(
          markerOffset: anim.value,
          rowTop: rowTop,
          rowHeight: rowHeight,
          isTrackStart: isTrackStart,
          isTrackEnd: isTrackEnd,
        );
        if (localY == null) return const SizedBox.shrink();

        return Positioned(
          left: 0,
          right: 0,
          top: localY - ringSizeHalf,
          height: TrainMarker.ringSize,
          child: Center(
            // The marker wraps PulseRing, which repeats for as long as the train
            // is live. Its own boundary so that perpetual animation repaints only
            // this 44px ring — the rows deliberately have no repaint boundaries of
            // their own (see the delegate in rail_track_timeline.dart), so without
            // this the whole visible list would repaint every pulse frame.
            child: RepaintBoundary(
              child: TrainMarker(stationName: stationName, arrived: arrived),
            ),
          ),
        );
      },
    );
  }
}
