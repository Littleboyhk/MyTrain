import 'package:flutter/material.dart';

import '../theme/app_theme.dart';
import '../theme/glass_theme.dart';
import 'result_card_style.dart';

/// `14:46  ●───── 16 h 14 m ─────●  07:00`
///
/// Departure time, a green origin dot, the leg duration, a red destination dot,
/// then the arrival time.
///
/// TWO ARRANGEMENTS, ONE VISUAL LANGUAGE. Both densities draw the same green
/// origin dot, gradient track and red destination dot; what changes is where the
/// duration sits, because that is what costs vertical space:
///
/// ```
/// default (two lines tall)        compact (one line tall)
///        16h 14m                  14:46 ●──── 16h 14m ────● 07:00
/// 14:46 ●────────────● 07:00
/// ```
///
/// The dots, gradient stops and glow are defined once in [_dot] and
/// [_lineSegment] and scaled by [ResultCardStyle], so the compact row is a
/// compression of the default visual rather than a second implementation of it.
/// An earlier compact version replaced the whole thing with a plain `→`, which
/// saved the same height but dropped the origin/destination colour cue.
///
/// [duration] is for the leg the user actually searched (FROM → TO), not
/// necessarily the train's full origin-to-destination run.
class JourneyDurationBar extends StatelessWidget {
  const JourneyDurationBar({
    super.key,
    this.departure,
    this.arrival,
    this.duration,
    this.arrivalDayOffset = 0,
    this.style = const ResultCardStyle(compact: false, dim: false),
  });

  /// Nullable: a train reached via a PNR lookup has no timetable attached. Each
  /// renders as an em dash rather than a plausible clock time.
  final String? departure;
  final String? arrival;
  final String? duration;

  /// +1 when arrival is the next day, shown as a small "+1d".
  final int arrivalDayOffset;

  /// Density and dimming for the card this bar belongs to.
  ///
  /// Defaults to the roomy, undimmed style so the widget keeps working
  /// standalone. The dots and the track are NOT dimmed at either density — they
  /// are structure, not information, and fading them makes the row look broken
  /// rather than quiet.
  final ResultCardStyle style;

  /// Findable handles for the route visual, so a test can assert the dots and
  /// track survive into compact mode instead of inferring it from pixels.
  static const Key originDotKey = Key('journeyBar.originDot');
  static const Key destinationDotKey = Key('journeyBar.destinationDot');
  static const Key trackKey = Key('journeyBar.track');

  double get _timeFontSize => style.compact ? 15 : 16;
  double get _sideGap => style.compact ? 6 : 12;
  double get _durationFontSize => style.compact ? 10.5 : 12;
  double get _dotSize => style.compact ? 7 : 9;
  double get _lineThickness => style.compact ? 1.25 : 1.5;
  double get _dotGlowBlur => style.compact ? 4 : 6;

  @override
  Widget build(BuildContext context) {
    final g = context.glass;
    final timeStyle = AppText.titleStrong.copyWith(
      color: style.text(g.textPrimary),
      fontSize: _timeFontSize,
      fontWeight: FontWeight.w700,
    );

    if (style.inlineTimes) return _oneLine(g, timeStyle);

    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        Text(departure ?? '—', style: timeStyle),
        SizedBox(width: _sideGap),
        Expanded(child: _stackedTrack(g)),
        SizedBox(width: _sideGap),
        Column(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            Text(arrival ?? '—', style: timeStyle),
            if (arrivalDayOffset > 0)
              Text(
                '+${arrivalDayOffset}d',
                style: AppText.label.copyWith(
                  color: style.text(g.textMuted),
                  fontSize: 10.5,
                ),
              ),
          ],
        ),
      ],
    );
  }

  /// Compact: `06:04 ●──── 13h 46m ────● 19:50`, one line tall.
  ///
  /// The duration sits ON the track, between two segments, rather than above it —
  /// that is the whole saving, since stacking it is what makes the default
  /// arrangement two lines tall. Splitting the track also keeps the gradient
  /// honest: green fades to muted on the left of the label, muted to red on the
  /// right, so the origin/destination reading survives the cut.
  ///
  /// The duration is [Flexible] and the segments are [Expanded], so a long
  /// duration string or a wide locale ellipsises the label instead of overflowing
  /// the row. The clock times are deliberately NOT flexible — they are the
  /// reason the row exists and must never be the thing that gets truncated.
  Widget _oneLine(GlassTheme g, TextStyle timeStyle) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        Text(departure ?? '—', style: timeStyle),
        SizedBox(width: _sideGap),
        _dot(g.statusGreen, originDotKey),
        Expanded(
          child: _lineSegment(
            key: trackKey,
            colors: [
              g.statusGreen.withValues(alpha: 0.55),
              g.textMuted.withValues(alpha: 0.45),
            ],
          ),
        ),
        Flexible(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 4),
            child: Text(
              duration ?? '—',
              maxLines: 1,
              softWrap: false,
              overflow: TextOverflow.ellipsis,
              style: AppText.label.copyWith(
                color: style.text(g.textSecondary),
                fontSize: _durationFontSize,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ),
        Expanded(
          child: _lineSegment(
            colors: [
              g.textMuted.withValues(alpha: 0.45),
              g.statusRed.withValues(alpha: 0.55),
            ],
          ),
        ),
        _dot(g.statusRed, destinationDotKey),
        SizedBox(width: _sideGap),
        Text(arrival ?? '—', style: timeStyle),
        if (arrivalDayOffset > 0)
          Text(
            '+${arrivalDayOffset}d',
            style: AppText.label.copyWith(
              color: style.text(g.textMuted),
              fontSize: 9.5,
            ),
          ),
      ],
    );
  }

  /// Default: duration label sitting directly above the dot-to-dot line.
  Widget _stackedTrack(GlassTheme g) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          duration ?? '—',
          style: AppText.label.copyWith(
            color: style.text(g.textSecondary),
            fontSize: _durationFontSize,
            fontWeight: FontWeight.w600,
          ),
        ),
        const SizedBox(height: 3),
        Row(
          children: [
            _dot(g.statusGreen, originDotKey),
            Expanded(
              child: _lineSegment(
                key: trackKey,
                colors: [
                  g.statusGreen.withValues(alpha: 0.55),
                  g.textMuted.withValues(alpha: 0.45),
                  g.statusRed.withValues(alpha: 0.55),
                ],
              ),
            ),
            _dot(g.statusRed, destinationDotKey),
          ],
        ),
      ],
    );
  }

  /// The connecting line. Shared by both densities; only [_lineThickness] and
  /// the gradient stops differ.
  Widget _lineSegment({required List<Color> colors, Key? key}) => Container(
        key: key,
        height: _lineThickness,
        margin: const EdgeInsets.symmetric(horizontal: 2),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(2),
          gradient: LinearGradient(colors: colors),
        ),
      );

  /// An endpoint dot with its glow. Shared by both densities; only [_dotSize] and
  /// [_dotGlowBlur] differ, so the compact dot is the same dot scaled down.
  Widget _dot(Color color, Key key) => Container(
        key: key,
        width: _dotSize,
        height: _dotSize,
        decoration: BoxDecoration(
          color: color,
          shape: BoxShape.circle,
          boxShadow: [
            BoxShadow(
              color: color.withValues(alpha: 0.55),
              blurRadius: _dotGlowBlur,
              spreadRadius: -1,
            ),
          ],
        ),
      );
}
