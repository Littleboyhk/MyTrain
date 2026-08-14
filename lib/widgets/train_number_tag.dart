import 'package:flutter/material.dart';

import '../theme/glass_theme.dart';
import 'result_card_style.dart';

/// Blue gradient box showing a train number in white bold — the shared tag used
/// wherever a train number appears (train cards, PNR result, route results) so
/// every train reads consistently.
class TrainNumberTag extends StatelessWidget {
  const TrainNumberTag(
    this.number, {
    super.key,
    this.fontSize = 13,
    this.dimmed = false,
  });

  final String number;
  final double fontSize;

  /// Mute the number for a result that has already departed or doesn't run
  /// today.
  ///
  /// THE GRADIENT AND SHADOW STAY AT FULL STRENGTH — only the glyphs fade. That
  /// is the whole point of the treatment: a departed train is still a real,
  /// tappable service the rider can open and track, so the card must not read as
  /// disabled. Fading the badge's fill too would turn a "you just missed this
  /// one" hint into a "this row is dead" one.
  final bool dimmed;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: EdgeInsets.symmetric(
        horizontal: fontSize * 0.72,
        vertical: fontSize * 0.34,
      ),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [GlassTheme.accentBlue, GlassTheme.accentIndigo],
        ),
        borderRadius: BorderRadius.circular(8),
        boxShadow: [
          BoxShadow(
            color: GlassTheme.accentBlue.withValues(alpha: 0.40),
            blurRadius: 10,
            spreadRadius: -2,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: Text(
        number,
        style: TextStyle(
          color: dimmed
              ? Colors.white.withValues(alpha: ResultCardStyle.dimAlpha)
              : Colors.white,
          fontSize: fontSize,
          fontWeight: FontWeight.w800,
          letterSpacing: 0.3,
        ),
      ),
    );
  }
}
