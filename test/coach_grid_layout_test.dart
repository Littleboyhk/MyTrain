// The coach grid's geometry, measured rather than eyeballed.
//
// SUCCEEDS coach_strip_top_clip_test.dart. That file existed for a specific bug:
// the rake used to be a horizontally-scrolling strip, a horizontal sliver hands
// each child a TIGHT cross-axis height, and a SELECTED tile scaled 1.07 and slid
// up 0.055 of its height — putting its painted top at about -1.4dp, where a
// scrollable's default clip cut it off square. That is unreachable now: the tiles
// live in a Column inside a card, and selection no longer moves anything.
//
// WHAT IS PORTED, BECAUSE THE FAILURE MODES OUTLIVED THE WIDGET. Nothing clipped
// at the top or bottom of its container; the report badge fully inside its row;
// the dashed track running UNDER the wheels rather than across the car body — the
// rail was positioned off a hand-tallied constant before, and drifted into the
// car bodies the moment the tile padding changed; and tapping through several
// coaches throwing nothing.
//
// WHAT IS DROPPED. The 96dp strip height, the 10dp headroom, the 67px stride and
// the `Clip.none` assertion. Those describe a widget that no longer exists.
//
// The fixture is 16525 CAPE SBC EXPRESS, the reported train.
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:my_train/data/coach_report_service.dart';
import 'package:my_train/models/coach_condition_report.dart';
import 'package:my_train/screens/coach_position_screen.dart';
import 'package:my_train/theme/glass_theme.dart';
import 'package:my_train/widgets/coach_grid.dart';
import 'package:my_train/widgets/coach_report_chips.dart';
import 'package:my_train/widgets/illustrated_coach.dart';

/// The reported rake. It carries no ENG entry, so the grid draws a synthetic loco
/// in slot 1 — the same sequence coach_grid_scaling_test.dart uses.
const String _sequence = 'LPR-GEN-GEN-A2-A1-H1-B5-B4-B3-B2-B1-M1-S7-S6-S5-S4-'
    'S3-S2-S1-GEN-GEN-SLRD';

/// Every carriage code in [_sequence]. GEN appears four times and is measured at
/// each occurrence.
const List<String> _codes = [
  'LPR', 'GEN', 'A2', 'A1', 'H1', 'B5', 'B4', 'B3', 'B2', 'B1', 'M1', //
  'S7', 'S6', 'S5', 'S4', 'S3', 'S2', 'S1', 'SLRD',
];

const String _journeyDate = '2026-08-14';

/// Feeds fixed reports to the screen so a badge actually renders. Without this the
/// service tries Supabase, returns nothing, and the badge — one of the things that
/// was being clipped — would never be built.
class _FakeCoachReportService extends CoachReportService {
  _FakeCoachReportService(super.ref, this._reports);

  final List<CoachConditionReport> _reports;

  @override
  Future<List<CoachConditionReport>> fetch({
    required String trainNumber,
    required String journeyDate,
    Duration window = kCoachReportWindow,
    DateTime? now,
  }) async =>
      _reports;
}

CoachConditionReport _report(String coach, CoachReportCategory category) =>
    CoachConditionReport(
      coachCode: coach,
      category: category,
      createdAt: DateTime.now().subtract(const Duration(minutes: 8)),
    );

/// Reports on a coach in row 1 (A2, the one the reported screenshot had selected)
/// and one several rows down (S3), so badge containment is exercised in both the
/// first row and a later one.
final List<CoachConditionReport> _reports = [
  _report('A2', CoachReportCategory.washroom),
  _report('A2', CoachReportCategory.smell),
  _report('S3', CoachReportCategory.washroom),
];

Widget _host({
  double textScale = 1.0,
  bool dark = true,
  String? journeyDate = _journeyDate,
}) {
  return ProviderScope(
    overrides: [
      coachReportServiceProvider.overrideWith(
        (ref) => _FakeCoachReportService(ref, _reports),
      ),
    ],
    child: MaterialApp(
      theme: ThemeData(
        brightness: dark ? Brightness.dark : Brightness.light,
        extensions: <ThemeExtension<dynamic>>[
          dark ? GlassTheme.dark : GlassTheme.light,
        ],
      ),
      home: Builder(
        builder: (context) => MediaQuery(
          data: MediaQuery.of(context)
              .copyWith(textScaler: TextScaler.linear(textScale)),
          child: CoachPositionScreen(
            trainNumber: '16525',
            trainName: 'CAPE SBC EXPRESS',
            coachPosition: _sequence,
            // Without a date the report feature stays inert and no badge is built.
            journeyDate: journeyDate,
          ),
        ),
      ),
    ),
  );
}

Future<void> _pump(
  WidgetTester tester, {
  double width = 393,
  double height = 1600,
  double textScale = 1.0,
  String? journeyDate = _journeyDate,
}) async {
  tester.view.physicalSize = Size(width, height);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);

  await tester.pumpWidget(_host(textScale: textScale, journeyDate: journeyDate));
  // Long enough for the report fetch to land. pumpAndSettle is avoided because
  // the aurora mesh animates forever, so settling never returns.
  await tester.pump(const Duration(milliseconds: 600));
}

/// The grid itself — the box every tile has to stay inside.
final Finder _grid = find.byType(CoachGrid);

/// The tile whose code label is [code].
Finder _tile(Finder codeText) =>
    find.ancestor(of: codeText, matching: find.byType(CoachCarWidget)).first;

/// The car graphic inside a tile: the painted box, wheels included.
Finder _car(Finder codeText) =>
    find.descendant(of: _tile(codeText), matching: find.byType(CustomPaint))
        .first;

/// The vertical band the wheels occupy inside a car's paint box.
///
/// The painter places wheel CENTRES at `height - wheelD/2`, so the wheels fill the
/// bottom [CoachCarMetrics.wheelFraction] of the box. Derived from the same public
/// constant the painter and the grid use, so a change to the car's proportions
/// moves this with it instead of stranding a hand-tallied number.
({double top, double bottom}) _wheelBand(WidgetTester tester, Finder car) {
  final r = tester.getRect(car);
  return (top: r.bottom - r.height * CoachCarMetrics.wheelFraction, bottom: r.bottom);
}

/// The dashed track lines, one per row, in row order.
final Finder _tracks = find.descendant(
  of: _grid,
  matching: find.byType(CoachTrackLine),
);

/// Clears the grid's selection.
///
/// `initState` picks the first non-engine, non-power-car coach "purely so the grid
/// opens on something" — on this rake LPR is a parcel van, so the opening pick is
/// the GEN behind it.
///
/// TWO TAPS ON THE SAME TILE, so this does not depend on which coach the screen
/// happened to pick: `_select` toggles, so the first tap selects LPR (releasing
/// whatever was selected) and the second releases LPR.
Future<void> _deselectAll(WidgetTester tester) async {
  for (var i = 0; i < 2; i++) {
    await tester.tap(find.text('LPR'));
    await tester.pump(const Duration(milliseconds: 400));
  }
}

void main() {
  // ---------------------------------------------------------------------------
  // 1. Every coach is present, and none of them is clipped
  // ---------------------------------------------------------------------------
  group('the grid', () {
    testWidgets('draws all 22 coaches plus a loco with no scrolling',
        (tester) async {
      // THE POINT OF THE REDESIGN, ASSERTED. The strip built roughly six of these
      // at a time and the rest had to be dragged into view.
      await _pump(tester);

      expect(find.byType(CoachCarWidget), findsNWidgets(23),
          reason: '22 coaches + the synthetic loco should all be laid out at '
              'once');
      for (final code in _codes) {
        expect(find.text(code), findsWidgets, reason: '$code is missing');
      }
      expect(find.text('ENG'), findsOneWidget,
          reason: 'this rake has no ENG token, so the head is synthesised');
    });

    testWidgets('holds every tile inside its own bounds', (tester) async {
      await _pump(tester);
      await _deselectAll(tester);

      final grid = tester.getRect(_grid);
      var measured = 0;

      for (final code in _codes) {
        final finder = find.text(code);
        for (var i = 0; i < finder.evaluate().length; i++) {
          final tile = tester.getRect(_tile(finder.at(i)));
          measured++;
          expect(tile.top, greaterThanOrEqualTo(grid.top - 0.5),
              reason: '$code is clipped by the top of the grid');
          expect(tile.bottom, lessThanOrEqualTo(grid.bottom + 0.5),
              reason: '$code overhangs the bottom of the grid');
          expect(tile.left, greaterThanOrEqualTo(grid.left - 0.5),
              reason: '$code hangs off the left of the grid');
          expect(tile.right, lessThanOrEqualTo(grid.right + 0.5),
              reason: '$code hangs off the right of the grid');
        }
      }
      expect(measured, greaterThan(20),
          reason: 'the sweep measured almost nothing — the finders are wrong, '
              'not the layout');
    });

    testWidgets('gives every row the same height and the same rhythm',
        (tester) async {
      // Guards the spec's "row spacing consistent" requirement, and guards the
      // grid against a tile whose intrinsic height drifts and silently stretches
      // one row.
      await _pump(tester);

      final tracks = _tracks;
      final count = tracks.evaluate().length;
      expect(count, 5,
          reason: '23 tiles at 5 per row is 5 rows; got $count dashed tracks');

      final tops = [
        for (var i = 0; i < count; i++) tester.getRect(tracks.at(i)).top,
      ];
      final pitches = [
        for (var i = 1; i < tops.length; i++) tops[i] - tops[i - 1],
      ];
      for (final p in pitches) {
        expect(p, moreOrLessEquals(pitches.first, epsilon: 0.5),
            reason: 'row pitch is uneven: $pitches');
      }
    });

    testWidgets('the last, short row keeps the same column pitch', (tester) async {
      // 23 tiles over 5 columns leaves 3 in the final row. They must stay on the
      // same pitch, left-aligned to the same first column as every full row
      // above, rather than spreading across the width.
      await _pump(tester);

      double pitch(Finder a, Finder b) =>
          tester.getRect(_tile(b)).center.dx - tester.getRect(_tile(a)).center.dx;

      // Row 1 is [ENG, LPR, GEN, GEN, A2]; the two GENs are adjacent columns.
      final rowOnePitch = pitch(find.text('GEN').at(0), find.text('GEN').at(1));
      // Row 5 is the tail: [GEN, GEN, SLRD] — the last two are adjacent.
      final tailPitch = pitch(find.text('GEN').at(3), find.text('SLRD'));

      expect(tailPitch, moreOrLessEquals(rowOnePitch, epsilon: 0.5),
          reason: 'the short final row was stretched to fill the width');

      // And it starts in the same column as row 1 does.
      expect(
        tester.getRect(_tile(find.text('GEN').at(2))).center.dx,
        moreOrLessEquals(
            tester.getRect(_tile(find.text('ENG'))).center.dx, epsilon: 0.5),
        reason: 'the short final row was centred instead of left-aligned',
      );
    });
  });

  // ---------------------------------------------------------------------------
  // 2. The dashed track
  // ---------------------------------------------------------------------------
  group('the dashed track', () {
    testWidgets('runs under the wheels, not across the car body',
        (tester) async {
      // PORTED BUG. The rail used to be a hand-positioned sibling of the strip's
      // list, so padding the tiles down moved them and left the rail behind — it
      // ended up 9dp above the bogies, drawn across the lower third of every car.
      // The grid derives the track's offset from the same constants the painter
      // uses, and this is what holds that.
      await _pump(tester);

      for (final code in ['A2', 'B3', 'S5', 'SLRD']) {
        final car = _car(find.text(code));
        final band = _wheelBand(tester, car);
        final row = _rowTrackFor(tester, tester.getRect(car));

        expect(row.center.dy, greaterThan(band.top),
            reason: '$code: the track is drawn across the car body — track at '
                '${row.center.dy.toStringAsFixed(1)}, wheels start at '
                '${band.top.toStringAsFixed(1)}');
        expect(row.center.dy, lessThanOrEqualTo(band.bottom + 1),
            reason: '$code: the track detached from the wheels — '
                '${(row.center.dy - band.bottom).toStringAsFixed(1)}dp below '
                'them');
      }
    });

    testWidgets('spans the full inner width of its row', (tester) async {
      await _pump(tester);
      final grid = tester.getRect(_grid);
      final track = tester.getRect(_tracks.first);

      expect(track.left, moreOrLessEquals(grid.left, epsilon: 0.5));
      expect(track.right, moreOrLessEquals(grid.right, epsilon: 0.5));
    });
  });

  // ---------------------------------------------------------------------------
  // 3. Selection
  // ---------------------------------------------------------------------------
  group('selection', () {
    testWidgets('does not move any tile', (tester) async {
      // THE INVARIANT THAT RETIRED THE CLIPPING BUG. The strip signalled selection
      // by scaling 1.07 and sliding up 0.055 of the tile's height, which is what
      // pushed its painted top past the container edge. The grid signals with a
      // ring and a bolder number instead, so nothing moves and there is nothing
      // to clip.
      await _pump(tester);
      await _deselectAll(tester);

      final before = tester.getRect(_tile(find.text('A2')));
      await tester.tap(find.text('A2'));
      await tester.pump(const Duration(milliseconds: 300));

      final after = tester.getRect(_tile(find.text('A2')));
      expect(after, before,
          reason: 'selecting A2 moved or resized its tile, which is how the '
              'clipping bug got in last time');
    });

    testWidgets('tapping through six coaches throws nothing', (tester) async {
      await _pump(tester);

      for (final code in ['A2', 'H1', 'B4', 'A1', 'S5', 'SLRD']) {
        final target = find.text(code);
        expect(target, findsOneWidget, reason: '$code is not laid out to tap');
        await tester.tap(target);
        await tester.pump(const Duration(milliseconds: 250));
        expect(tester.takeException(), isNull, reason: 'tapping $code threw');
      }
    });

    testWidgets('the selected coach reaches the detail card below the grid',
        (tester) async {
      // The grid is the primary element and the detail card is the RESPONSE to
      // tapping it, so the wiring between them is the thing worth pinning.
      await _pump(tester);
      await tester.tap(find.text('M1'));
      await tester.pump(const Duration(milliseconds: 300));

      expect(find.textContaining('AC 3-Tier Economy'), findsWidgets,
          reason: 'tapping M1 did not update the coach detail');
    });
  });

  // ---------------------------------------------------------------------------
  // 4. The report badge
  // ---------------------------------------------------------------------------
  group('the report badge', () {
    testWidgets('sits fully inside the grid, in row 1 and in a later row',
        (tester) async {
      // PORTED BUG. The strip's badge hung at `Positioned(top: -5, right: -5)`,
      // outside every box that could have contained it, and the scrollable clipped
      // it square. A2 is in row 1 and S3 is three rows down; both are laid out now,
      // so both can be measured — under the strip S3's tile did not exist yet.
      await _pump(tester);

      final badges = find.byType(CoachReportBadge);
      expect(badges, findsWidgets,
          reason: 'no badge was built, so nothing here is being tested');

      final grid = tester.getRect(_grid);
      for (var i = 0; i < badges.evaluate().length; i++) {
        final b = tester.getRect(badges.at(i));
        expect(b.top, greaterThanOrEqualTo(grid.top - 0.5),
            reason: 'badge $i is clipped by the top of the grid');
        expect(b.bottom, lessThanOrEqualTo(grid.bottom + 0.5));
        expect(b.right, lessThanOrEqualTo(grid.right + 0.5),
            reason: 'badge $i hangs off the right edge');
      }
    });

    testWidgets('does not shift the geometry of the coach it marks',
        (tester) async {
      await _pump(tester);
      // Both in row 1: A2 carries two reports, the GEN beside it carries none.
      final withBadge = tester.getRect(_tile(find.text('A2')));
      final without = tester.getRect(_tile(find.text('GEN').at(1)));

      expect(withBadge.width, moreOrLessEquals(without.width, epsilon: 0.5),
          reason: 'a badge resized its tile, so a report would reflow the grid');
      expect(withBadge.height, moreOrLessEquals(without.height, epsilon: 0.5),
          reason: 'a badge resized its tile, so a report would reflow the grid');
      expect(withBadge.top, moreOrLessEquals(without.top, epsilon: 0.5),
          reason: 'a badge moved its tile off its row baseline');
    });
  });

  // ---------------------------------------------------------------------------
  // 5. Text scale
  // ---------------------------------------------------------------------------
  group('at the grid text-scale ceiling', () {
    testWidgets('rows keep their height and nothing overflows', (tester) async {
      // The tile's slots are fixed and both labels scale down into them, so text
      // scale cannot change a row's height.
      //
      // REPORTS OFF, DELIBERATELY. At 1.5x with a journey date the screen throws
      // "A RenderFlex overflowed" from the crowdsourced-report card BELOW the grid,
      // and a widget test fails on any recorded exception. That card is untouched
      // here and it is horizontal overflow, not the grid; it is recorded in its own
      // test below rather than silently swallowed.
      final heights = <double, double>{};
      for (final scale in <double>[1.0, 1.5]) {
        await _pump(tester, textScale: scale, journeyDate: null);
        expect(tester.takeException(), isNull,
            reason: 'the grid itself overflowed at ${scale}x');
        heights[scale] = tester.getRect(_tile(find.text('A2'))).height;
      }

      expect(heights[1.5], moreOrLessEquals(heights[1.0]!, epsilon: 0.5),
          reason: 'row height moved with text scale — the fixed slots leaked');
    });

    testWidgets('the report card below is what overflows at 1.5x, not the grid',
        (tester) async {
      // RECORDS THE OUT-OF-SCOPE BUG rather than leaving it as a silent
      // `takeException()` above. If someone fixes the report card, this fails and
      // the note above can go.
      await _pump(tester, textScale: 1.5);
      final thrown = tester.takeException();
      expect(thrown, isA<FlutterError>(),
          reason: 'the 1.5x overflow from the report card is gone — remove the '
              'workaround in the test above');
      expect(thrown.toString(), contains('overflowed'));
    });
  });
}

/// The dashed track belonging to the row that [car] sits in.
///
/// Rows are a private widget, so the row is identified by geometry: the track
/// whose vertical position falls just below this car's box.
Rect _rowTrackFor(WidgetTester tester, Rect car) {
  final tracks = _tracks;
  Rect? best;
  for (var i = 0; i < tracks.evaluate().length; i++) {
    final r = tester.getRect(tracks.at(i));
    if (r.center.dy >= car.top && r.center.dy <= car.bottom + 2) {
      if (best == null || (r.center.dy - car.bottom).abs() <
          (best.center.dy - car.bottom).abs()) {
        best = r;
      }
    }
  }
  expect(best, isNotNull, reason: 'no dashed track found on this car\'s row');
  return best!;
}
