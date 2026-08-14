import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';

import '../models/delay_status.dart';
import '../theme/motion.dart';

/// Color-coded running-status chip with a one-shot shine sweep on appearance.
///
/// Keyed by [status] so the shimmer + fade replays whenever the status
/// changes (e.g. on time → delayed), drawing the eye to the new state.
class DelayChip extends StatelessWidget {
  const DelayChip({
    super.key,
    required this.status,
    required this.delayMinutes,
  });

  final DelayStatus status;
  final int delayMinutes;

  @override
  Widget build(BuildContext context) {
    final color = status.color;

    // THE SAME BOX AS THE PROVENANCE PILL, DELIBERATELY.
    //
    // Reported from a realme X7 5G: "Delayed 9 min" dominated the hero card's
    // status header, next to "Real-Time API" in a pill less than two-thirds its
    // height. Both are status furniture on the same row, so neither should be
    // louder than the other; the delay's colour is what carries the urgency, not
    // its size.
    //
    // These four numbers — 8/3 padding, a 12px icon, a 4px gap and a 10.5px
    // label — are the pill's, and journey_hero_card.dart's `_sourcePill` holds
    // the other copy. They are asserted equal in delay_chip_fit_test.dart
    // ("the chip and the provenance pill are visually balanced"), so a drift in
    // either place fails rather than quietly unbalancing the row again.
    final chip = Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: color.withValues(alpha: 0.45)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(status.icon, size: 12, color: color),
          const SizedBox(width: 4),
          // FLEXIBLE SO THE LABEL ELLIPSIZES INSTEAD OF ESCAPING THE CARD. The
          // one caller caps this chip at 55% of the header row, and the label is
          // not bounded by the design: it grows with the minute count ("Delayed
          // 1234 min") and again with the user's text scale. Without this the
          // Text demands its intrinsic width and paints outside the cap.
          Flexible(
            child: Text(
              status.label(delayMinutes),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: color,
                fontSize: 10.5,
                fontWeight: FontWeight.w700,
                letterSpacing: 0.2,
              ),
            ),
          ),
        ],
      ),
    );

    return chip
        .animate(key: ValueKey(status))
        .fadeIn(duration: Motion.fast)
        .scaleXY(begin: 0.92, end: 1.0, duration: Motion.fast, curve: Motion.standard)
        .shimmer(
          delay: const Duration(milliseconds: 160),
          duration: Motion.shimmerSweep,
          color: Colors.white.withValues(alpha: 0.35),
          angle: 0.5,
        );
  }
}
