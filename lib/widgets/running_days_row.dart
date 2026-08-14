import 'package:flutter/material.dart';

import '../l10n/app_localizations.dart';
import '../models/train_summary.dart';
import '../theme/app_theme.dart';
import '../theme/glass_theme.dart';
import 'result_card_style.dart';

/// Shows when a train actually runs.
///
///  * All seven days  -> a single green "Daily".
///  * Otherwise       -> a 7-slot weekday row (Sunday first) where only the
///                       days the train runs are highlighted; the rest are
///                       dimmed.
///  * Unknown         -> falls back to the train's own [TrainSummary.daysLabel]
///                       in muted text. We never render a green "Daily" for a
///                       train whose real schedule we don't know.
///
/// Source of truth is RailKit's `running_days` bitmask, which is
/// **Monday-first** (`runsOnWeekday` handles the offset), while the display
/// order here is Sunday-first to match common Indian rail apps.
class RunningDaysRow extends StatelessWidget {
  const RunningDaysRow({
    super.key,
    required this.train,
    this.highlightDate,
    this.style = const ResultCardStyle(compact: false, dim: false),
    this.showNotRunningToday = false,
  });

  final TrainSummary train;

  /// Which day to mark as "the one you're looking at" — underlined. Defaults to
  /// today; pass the selected date when the list is filtered to a specific day.
  ///
  /// Marking is independent of running/not-running: an underlined but dimmed
  /// letter is the useful signal "this train does NOT run on your date".
  final DateTime? highlightDate;

  /// Density and dimming for the card this row belongs to.
  ///
  /// Compact mode shrinks the letters and their gaps and switches to the
  /// single-character weekday labels. The running/not-running GREEN ENCODING
  /// SURVIVES COMPACT MODE — the row is the only place the card says which days
  /// the service operates, so collapsing it to "today is bold, everything else
  /// is grey" would buy a few pixels by deleting the information the row exists
  /// to carry.
  final ResultCardStyle style;

  /// Render the "not running today" label in the trailing slot.
  ///
  /// SEPARATE FROM [style]'s `dim`, deliberately. A departed train and a train
  /// that doesn't run today both render muted, but only the second one gets a
  /// label, because only the second one needs the rider to do something
  /// different (come back another day rather than catch the next service). The
  /// caller decides; this widget never infers "departed" from a clock.
  final bool showNotRunningToday;

  /// Display order: Sunday → Saturday, expressed as Dart weekday constants.
  static const List<int> _displayOrder = [
    DateTime.sunday,
    DateTime.monday,
    DateTime.tuesday,
    DateTime.wednesday,
    DateTime.thursday,
    DateTime.friday,
    DateTime.saturday,
  ];

  /// Two-character abbreviations, used at the default density.
  static const List<String> _fallbackLetters = [
    'S', 'M', 'T', 'W', 'Th', 'F', 'Sa',
  ];

  /// Strictly single-character, used in compact mode. `T`/`T` and `S`/`S`
  /// repeat, which is the standard, universally-read shorthand — position
  /// disambiguates them.
  static const List<String> _fallbackLettersCompact = [
    'S', 'M', 'T', 'W', 'T', 'F', 'S',
  ];

  @override
  Widget build(BuildContext context) {
    final g = context.glass;
    final t = L10n.of(context);

    // Unknown schedule -> honest muted fallback, not a green "Daily". And when
    // even the label is absent, say so rather than render an empty line.
    if (train.runningDaysMask == null) {
      return Text(
        // Em dash matches the app's existing missing-data convention and stays
        // locale-neutral; daysLabel itself is provider text, never localised.
        train.daysLabel ?? '—',
        style: AppText.label.copyWith(
          color: style.text(g.textMuted),
          fontSize: style.compact ? 11.5 : 12.5,
        ),
      );
    }

    if (train.runsDaily) {
      return Row(
        children: [
          Text(
            t.runsDaily,
            style: AppText.label.copyWith(
              color: style.text(g.statusGreen),
              fontSize: style.compact ? 12 : 13,
              fontWeight: FontWeight.w700,
            ),
          ),
          ..._trailing(g, t),
        ],
      );
    }

    final letters = _letters(t);
    final marked = (highlightDate ?? DateTime.now()).weekday;
    final gap = style.compact ? 5.0 : 8.0;
    return Row(
      children: [
        for (var i = 0; i < _displayOrder.length; i++) ...[
          if (i > 0) SizedBox(width: gap),
          _dayLetter(
            g,
            letters[i],
            on: train.runsOnWeekday(_displayOrder[i]) ?? false,
            marked: _displayOrder[i] == marked,
          ),
        ],
        ..._trailing(g, t),
      ],
    );
  }

  /// The right-hand slot: at most one label, "not running today" winning over
  /// "runs until X" because it is the fact that changes what the rider does now.
  ///
  /// The label is [Expanded] and right-aligned rather than a fixed-width child
  /// after a [Spacer]. With a Spacer it overflowed the row by 65px as soon as the
  /// letters and the label together exceeded the card width — which the English
  /// string already does on a narrow phone, and which a longer translation would
  /// do everywhere. Expanded lets it ellipsise instead of throwing.
  List<Widget> _trailing(GlassTheme g, L10n t) {
    final Widget? label = showNotRunningToday
        ? Text(
            t.notRunningToday,
            textAlign: TextAlign.end,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: AppText.label.copyWith(
              color: g.statusRed.withValues(alpha: 0.85),
              fontSize: style.compact ? 10.5 : 11.5,
              fontWeight: FontWeight.w700,
            ),
          )
        : train.runsUntilLabel != null
            ? _untilLabel(g, t)
            : null;

    if (label == null) return const [];
    return [
      SizedBox(width: style.compact ? 6 : 8),
      Expanded(child: label),
    ];
  }

  /// 7 localized abbreviations, Sunday first. Falls back to English if a
  /// translation is malformed, so the row never renders empty.
  List<String> _letters(L10n t) {
    final raw = style.compact ? t.weekdayLettersCompact : t.weekdayLetters;
    final parts = raw.split(',').map((e) => e.trim()).toList();
    if (parts.length == 7 && parts.every((p) => p.isNotEmpty)) return parts;
    return style.compact ? _fallbackLettersCompact : _fallbackLetters;
  }

  Widget _dayLetter(
    GlassTheme g,
    String label, {
    required bool on,
    bool marked = false,
  }) {
    final color = style.text(
      on ? g.statusGreen : g.textMuted.withValues(alpha: 0.55),
    );
    return Text(
      label,
      style: AppText.label.copyWith(
        color: color,
        fontSize: style.compact ? 11.5 : 12.5,
        fontWeight: on || marked ? FontWeight.w700 : FontWeight.w500,
        decoration: marked ? TextDecoration.underline : null,
        decorationColor: color,
        decorationThickness: 2,
      ),
    );
  }

  Widget _untilLabel(GlassTheme g, L10n t) => Text(
        t.runsUntil(train.runsUntilLabel!),
        textAlign: TextAlign.end,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: AppText.label.copyWith(
          color: style.text(g.textMuted),
          fontSize: style.compact ? 10.5 : 11.5,
        ),
      );
}
