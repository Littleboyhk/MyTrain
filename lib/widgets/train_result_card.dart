import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/train_platform_provider.dart';
import '../l10n/app_localizations.dart';
import '../models/train_summary.dart';
import '../theme/app_theme.dart';
import '../theme/glass_theme.dart';
import '../utils/departure_status.dart';
import '../utils/haptics.dart';
import 'glass_surface.dart';
import 'journey_duration_bar.dart';
import 'result_card_style.dart';
import 'route_map_slot.dart';
import 'running_days_row.dart';
import 'train_number_tag.dart';

/// One train in the search results.
///
/// TWO DENSITIES, ONE INFORMATION SET. The default layout is six rows; compact
/// mode ([ResultCardStyle.compact]) is three, and the difference is row COUNT,
/// not type scale:
///
/// ```
/// default                          compact
/// ────────────────────────────     ─────────────────────────────────────
/// [satellite map, if enabled]      12951  06:04 → 19:50 · 13h 46m
/// 12951                Rajdhani    Mumbai Central - New Delhi…  Rajdhani
/// 06:04  ●─ 13h 46m ─●  19:50     S M T W T F S    Not running today
/// Mumbai Central - New Delhi
/// Rajdhani Express
/// S M T W T F S
/// [Platform 1] [Live GPS]
/// ```
///
/// Nothing is deleted in compact mode, only relocated or hidden: the duration
/// moves onto the times line, the train type moves onto the name line, and
/// platform / live-GPS remain fetched and remain visible on the live journey this
/// card opens. Which rows survive is decided in [ResultCardStyle], not here, so
/// the row-count claim is one readable table rather than scattered `if`s.
///
/// This widget is public specifically so the density can be asserted against the
/// real widget tree — "the chip row is gone" is only a meaningful test if it can
/// look at the card the app actually builds.
class TrainResultCard extends StatelessWidget {
  const TrainResultCard({
    super.key,
    required this.train,
    required this.onTap,
    required this.boardingCode,
    required this.now,
    this.highlightDate,
    this.compact = false,
    this.autoFetchPlatform = false,
  });

  final TrainSummary train;
  final VoidCallback onTap;

  /// The FROM station the user picked — the platform shown is the one they
  /// actually board at, not the train's origin.
  final String boardingCode;

  /// The instant to judge "already departed" against, passed in from the list so
  /// every card on screen agrees. See [ResultDimState].
  final DateTime now;

  /// Which day the running-days row should mark as selected. Null in the
  /// "All Dates" state, which is also what tells the past-departure check that
  /// there is no single date to reason about.
  final DateTime? highlightDate;

  /// The user's density preference (Settings › Search results).
  ///
  /// Controls spacing, type size and row count. It does NOT gate the dimming
  /// below — see [ResultDimState].
  final bool compact;

  /// Whether to look the platform up immediately rather than on tap. The caller
  /// grants this to the first few cards only, to keep one search from spending a
  /// RailKit request per result.
  final bool autoFetchPlatform;

  @override
  Widget build(BuildContext context) {
    final g = context.glass;

    final dim = ResultDimState.of(
      train: train,
      searchedDate: highlightDate,
      now: now,
    );
    final style = ResultCardStyle(compact: compact, dim: dim.isDim);

    return Padding(
      padding: EdgeInsets.only(bottom: style.cardSpacing),
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: DecoratedBox(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(20),
            boxShadow: [
              BoxShadow(
                color: GlassTheme.accentViolet
                    .withValues(alpha: g.isDark ? 0.30 : 0.18),
                blurRadius: 44,
                spreadRadius: -6,
                offset: const Offset(0, 8),
              ),
            ],
          ),
          child: GlassSurface(
            radius: 20,
            blur: 20,
            strong: true,
            glow: true,
            padding: EdgeInsets.all(style.cardPadding),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: style.compact
                  ? _compactRows(context, g, style, dim)
                  : _defaultRows(context, g, style, dim),
            ),
          ),
        ),
      ),
    );
  }

  // ---------------------------------------------------------------------------
  // Compact — three content lines
  // ---------------------------------------------------------------------------

  List<Widget> _compactRows(
    BuildContext context,
    GlassTheme g,
    ResultCardStyle style,
    ResultDimState dim,
  ) {
    return [
      // 1) Number badge + times + duration, all on one line. The badge is a
      // fixed width (train numbers are five digits), so the times still line up
      // down the list.
      Row(
        children: [
          TrainNumberTag(
            train.number,
            fontSize: style.numberTagFontSize,
            dimmed: style.dim,
          ),
          SizedBox(width: style.badgeToTimesGap),
          Expanded(
            child: JourneyDurationBar(
              departure: train.departure,
              arrival: train.arrival,
              duration: train.duration,
              arrivalDayOffset: train.arrivalDayOffset,
              style: style,
            ),
          ),
        ],
      ),
      SizedBox(height: style.gapAfterTimes),

      // 2) Name, with the train type taking the space the chip row used to.
      Row(
        crossAxisAlignment: CrossAxisAlignment.baseline,
        textBaseline: TextBaseline.alphabetic,
        children: [
          Expanded(child: _name(g, style)),
          const SizedBox(width: 8),
          Text(train.type, style: _typeStyle(g, style)),
        ],
      ),
      SizedBox(height: style.gapAfterName),

      // 3) Day letters, with "Not running today" inline at the end of the same
      // row rather than below it.
      RunningDaysRow(
        train: train,
        highlightDate: highlightDate,
        style: style,
        showNotRunningToday: dim.notRunningToday,
      ),
    ];
  }

  // ---------------------------------------------------------------------------
  // Default — unchanged
  // ---------------------------------------------------------------------------

  List<Widget> _defaultRows(
    BuildContext context,
    GlassTheme g,
    ResultCardStyle style,
    ResultDimState dim,
  ) {
    return [
      if (style.showRouteMap)
        RouteMapSlot(
          trainNumber: train.number,
          fromCode: train.fromCode,
          toCode: train.toCode,
          height: 130,
        ),
      // Train number badge, left-aligned.
      Row(
        children: [
          TrainNumberTag(
            train.number,
            fontSize: style.numberTagFontSize,
            dimmed: style.dim,
          ),
          const Spacer(),
          Text(train.type, style: _typeStyle(g, style)),
        ],
      ),
      SizedBox(height: style.gapAfterHeader),

      // Departure → duration → arrival, one row.
      JourneyDurationBar(
        departure: train.departure,
        arrival: train.arrival,
        duration: train.duration,
        arrivalDayOffset: train.arrivalDayOffset,
        style: style,
      ),
      SizedBox(height: style.gapAfterTimes),

      // Train name below the times.
      _name(g, style),
      SizedBox(height: style.gapAfterName),

      // "Runs Daily", or the S M T W T F S row from RailKit's real
      // running_days mask.
      RunningDaysRow(
        train: train,
        highlightDate: highlightDate,
        style: style,
        showNotRunningToday: dim.notRunningToday,
      ),
      if (style.showChipRow) ...[
        SizedBox(height: style.gapAfterDays),
        Row(
          children: [
            PlatformChip(
              trainNumber: train.number,
              stationCode: boardingCode,
              autoFetch: autoFetchPlatform,
            ),
            const SizedBox(width: 8),
            resultChip(g, L10n.of(context).liveGps),
          ],
        ),
      ],
    ];
  }

  // ---------------------------------------------------------------------------

  Widget _name(GlassTheme g, ResultCardStyle style) => Text(
        train.name,
        maxLines: style.nameMaxLines,
        overflow: TextOverflow.ellipsis,
        style: TextStyle(
          color: style.text(g.textPrimary),
          fontSize: style.nameFontSize,
          height: style.nameHeight,
          fontWeight: FontWeight.w700,
        ),
      );

  TextStyle _typeStyle(GlassTheme g, ResultCardStyle style) =>
      AppText.label.copyWith(
        color: style.text(g.textMuted),
        fontSize: style.typeFontSize,
      );
}

/// The rounded pill used for the platform and live-GPS chips.
Widget resultChip(
  GlassTheme g,
  String label, {
  Color? accent,
  Widget? trailing,
}) {
  final on = accent ?? g.textSecondary;
  return Container(
    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
    decoration: BoxDecoration(
      color: accent == null
          ? g.fillStrong
          : accent.withValues(alpha: g.isDark ? 0.18 : 0.12),
      borderRadius: BorderRadius.circular(999),
      border: Border.all(
        color: accent == null
            ? g.border.withValues(alpha: 0.15)
            : accent.withValues(alpha: 0.40),
      ),
    ),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          label,
          style: TextStyle(
            color: on,
            fontSize: 11,
            fontWeight: accent == null ? FontWeight.w600 : FontWeight.w700,
          ),
        ),
        if (trailing != null) ...[
          const SizedBox(width: 5),
          trailing,
        ],
      ],
    ),
  );
}

/// Shows the REAL boarding platform for this train at the user's FROM station.
///
/// Falls back to "Platform TBA" whenever the number genuinely isn't known
/// (no backend configured, request failed, or the railway publishes none) —
/// it never guesses a number.
///
/// QUOTA: when [autoFetch] is false the lookup is deferred until the user taps
/// the chip, so a long result list doesn't spend one RailKit request per card.
class PlatformChip extends ConsumerStatefulWidget {
  const PlatformChip({
    super.key,
    required this.trainNumber,
    required this.stationCode,
    required this.autoFetch,
  });

  final String trainNumber;
  final String stationCode;
  final bool autoFetch;

  @override
  ConsumerState<PlatformChip> createState() => _PlatformChipState();
}

class _PlatformChipState extends ConsumerState<PlatformChip> {
  bool _requested = false;

  bool get _active => widget.autoFetch || _requested;

  @override
  Widget build(BuildContext context) {
    final g = context.glass;
    final t = L10n.of(context);

    if (!_active) {
      return GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () {
          Haptics.tap();
          setState(() => _requested = true);
        },
        child: resultChip(
          g,
          t.platformTba,
          trailing: Icon(Icons.touch_app_rounded, size: 12, color: g.textMuted),
        ),
      );
    }

    final async = ref.watch(stationPlatformProvider(
      PlatformQuery(
        trainNumber: widget.trainNumber,
        stationCode: widget.stationCode,
      ),
    ));

    return async.when(
      loading: () => resultChip(g, '${t.platformTba}…'),
      error: (_, _) => resultChip(g, t.platformTba),
      data: (pf) => pf == null
          ? resultChip(g, t.platformTba)
          : resultChip(
              g,
              t.platformNumber(pf),
              accent: GlassTheme.accentBlue,
            ),
    );
  }
}
