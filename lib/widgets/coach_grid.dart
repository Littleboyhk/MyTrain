import 'package:flutter/material.dart';

import '../models/coach_position.dart';
import 'illustrated_coach.dart';

/// The rake drawn as a wrapping grid: every coach visible at once, five per row
/// on a typical phone, each carriage resting on a dashed track.
///
/// REPLACES A HORIZONTALLY-SCROLLING STRIP. The strip showed roughly six of a
/// 23-coach rake at a time, so answering "where is my coach in the train" meant
/// dragging sideways and holding the rest in your head. Wrapping trades a taller
/// card for the whole composition in one glance, which is the actual question
/// this screen exists to answer.
///
/// ROWS ARE CHUNKED EXPLICITLY rather than handed to a [Wrap]. Two things need a
/// handle a `Wrap` does not give: one continuous dashed track per row (a `Wrap`
/// exposes no per-run child list to paint behind), and an even row rhythm
/// independent of how tall any single tile turns out.
class CoachGrid extends StatelessWidget {
  const CoachGrid({
    super.key,
    required this.position,
    this.selectedIndex,
    this.onSelect,
    this.reportsByCoach = const <String, int>{},
  });

  final CoachPosition position;

  /// Index into [CoachPosition.coaches], or null when nothing is selected.
  final int? selectedIndex;

  final ValueChanged<int>? onSelect;

  /// Report counts keyed by uppercase coach code.
  final Map<String, int> reportsByCoach;

  /// Preferred columns per row, and the floor a column may not fall below.
  ///
  /// Five is the reference design's density, and it is a PHONE density — see
  /// [maxColumnWidth] for what happens above phone widths. The floor is what
  /// makes it hold on a small phone: five columns need ~54dp each to seat a
  /// 4-character code at 16px with breathing room, so at 320dp (iPhone SE, and
  /// the narrow end of the scaling sweep) — where five columns would be ~47dp —
  /// the grid drops to four and each column gets ~60dp instead. At 393dp (the
  /// reported realme X7 5G) five columns land near 60dp and the floor never
  /// trips.
  static const int preferredColumns = 5;
  static const int fallbackColumns = 4;
  static const double minColumnWidth = 54;

  /// The widest a column may get before the grid adds another one instead.
  ///
  /// WITHOUT THIS, A WIDE SURFACE STRETCHES THE CARRIAGES INSTEAD OF THE ROW.
  /// Five columns of a 1500dp landscape/tablet surface are ~288dp each, and
  /// [CoachCarMetrics.bodyHeightFor] clamps height at
  /// [CoachCarMetrics.maxBodyHeight] — so the car drew at roughly 8:1 rather
  /// than the reference design's 2:1, a sausage with four wheels under it. The
  /// cap is exactly the width at which a 2:1 body reaches that height clamp, so
  /// past it the grid gets wider by fitting MORE coaches per row, which is also
  /// the better answer to "show me the whole train".
  ///
  /// Above every phone width, so the density rule below is untouched there: at
  /// 393dp a column is ~67dp and at 320dp ~65dp, both under the cap.
  static const double maxColumnWidth =
      CoachCarMetrics.maxBodyHeight * CoachCarMetrics.bodyAspect + columnInset;

  /// Vertical gap between rows.
  static const double rowGap = 18;

  /// Horizontal breathing room shaved off each column for the car body.
  static const double columnInset = 4;

  /// Columns that fit in [available] width.
  ///
  /// Static and pure so the layout tests can assert the density rule directly
  /// instead of counting painted tiles.
  static int columnsFor(double available) {
    // Room for wider-than-a-phone: keep the carriages at their proper
    // proportions and spend the extra width on more of them per row.
    //
    // CEIL, NOT FLOOR. Flooring counts how many capped columns FIT and then
    // hands them the remainder anyway — 500dp floors to 6 columns of 83dp, back
    // over the cap it was meant to enforce. Ceiling divides the width into
    // columns no wider than the cap. It cannot undershoot the floor either: this
    // branch only runs above 5 × the cap, where the result stays above 60dp.
    if (available / preferredColumns > maxColumnWidth) {
      return (available / maxColumnWidth).ceil();
    }
    if (available / preferredColumns >= minColumnWidth) return preferredColumns;
    return fallbackColumns;
  }

  @override
  Widget build(BuildContext context) {
    // The engine is prepended when the feed did not name one, exactly as the
    // strip did: the rake order is still meaningful, only the head is inferred.
    // Drawn without a position number either way, so it reads as the reference
    // point rather than as coach 1.
    final synthetic = !position.engineKnown;
    final coaches = position.coaches;

    return LayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.maxWidth;
        final columns = columnsFor(width);
        final columnWidth = width / columns;
        final tileWidth = columnWidth - columnInset;

        // Flatten the synthetic loco and the real coaches into one list of
        // slots, so row chunking does not have to special-case the head.
        final slots = <_Slot>[
          if (synthetic) const _Slot.syntheticLoco(),
          for (final c in coaches) _Slot.coach(c),
        ];

        final rows = <Widget>[];
        for (var start = 0; start < slots.length; start += columns) {
          final end = (start + columns).clamp(0, slots.length);
          final rowSlots = slots.sublist(start, end);
          rows.add(_CoachRow(
            slots: rowSlots,
            columns: columns,
            columnWidth: columnWidth,
            tileWidth: tileWidth,
            selectedIndex: selectedIndex,
            onSelect: onSelect,
            reportsByCoach: reportsByCoach,
          ));
        }

        return Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            for (var i = 0; i < rows.length; i++) ...[
              if (i > 0) const SizedBox(height: rowGap),
              rows[i],
            ],
          ],
        );
      },
    );
  }
}

/// One slot in the grid: either a real coach or the inferred head-of-rake loco.
class _Slot {
  const _Slot.coach(this.coach) : isSyntheticLoco = false;
  const _Slot.syntheticLoco()
      : coach = null,
        isSyntheticLoco = true;

  final CoachInfo? coach;
  final bool isSyntheticLoco;
}

/// One row of the grid: the dashed track, with the row's tiles over it.
class _CoachRow extends StatelessWidget {
  const _CoachRow({
    required this.slots,
    required this.columns,
    required this.columnWidth,
    required this.tileWidth,
    required this.selectedIndex,
    required this.onSelect,
    required this.reportsByCoach,
  });

  final List<_Slot> slots;
  final int columns;
  final double columnWidth;
  final double tileWidth;
  final int? selectedIndex;
  final ValueChanged<int>? onSelect;
  final Map<String, int> reportsByCoach;

  @override
  Widget build(BuildContext context) {
    final tileHeight = CoachCarMetrics.tileHeightFor(tileWidth);
    final bodyHeight = CoachCarMetrics.bodyHeightFor(tileWidth);

    // The dashed line must pass UNDER the wheels rather than across the bodies.
    // Derived from the same numbers the painter uses, so a change to the car's
    // proportions moves the track with it — the strip's rail was positioned off
    // a hand-tallied constant and drifted across the tiles the moment the tile
    // padding changed.
    final trackTop = CoachCarMetrics.numberSlot +
        CoachCarMetrics.numberGap +
        bodyHeight -
        1;

    return SizedBox(
      height: tileHeight,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Positioned(
            left: 0,
            right: 0,
            top: trackTop,
            child: const CoachTrackLine(),
          ),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              for (final slot in slots)
                SizedBox(
                  width: columnWidth,
                  child: Center(child: _tile(slot)),
                ),
              // Pads a short final row so its tiles stay left-aligned on the
              // same column pitch as every full row above it.
              if (slots.length < columns)
                SizedBox(width: columnWidth * (columns - slots.length)),
            ],
          ),
        ],
      ),
    );
  }

  Widget _tile(_Slot slot) {
    if (slot.isSyntheticLoco) {
      return CoachCarWidget(
        coachCode: 'ENG',
        coachClass: CoachType.engine,
        width: tileWidth,
        isEngine: true,
        semanticLabel: 'Engine',
      );
    }
    final coach = slot.coach!;
    return CoachCarWidget.fromInfo(
      coach,
      width: tileWidth,
      selected: selectedIndex == coach.index,
      reportCount: reportsByCoach[coach.code.toUpperCase()] ?? 0,
      onTap: onSelect == null ? null : () => onSelect!(coach.index),
    );
  }
}
