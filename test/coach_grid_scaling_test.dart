// The coach grid under the system font-size setting, and its wrap density.
//
// SUCCEEDS coach_strip_scaling_test.dart. THE BUG THAT FILE EXISTS FOR: every car
// in the old strip was a fixed 58dp box holding a centre-aligned column of icon +
// code + bogies, and only the code scaled with the system text scale. Once the
// column outgrew 58dp the excess was split top and bottom, so the icon was cut off
// the TOP of every card — reported from a realme X7 5G. Measured on the real 16525
// sequence at 393dp: clean to 1.7x, 1dp of overflow at 1.8x, 5dp at 2.0x.
//
// The grid is still a fixed-geometry diagram, so the same trap exists: a row's
// height is derived from the column width, and both labels sit in fixed slots. The
// sweep below is what holds the cap that keeps them there.
//
// ALSO HOLDS THE WRAP DENSITY, which is new. The spec asks for 5 coaches per row on
// a typical phone with a fallback to 4 if that crowds a small screen, and names the
// realme X7 as the device to check. Answered by measurement here rather than by
// eye — see [CoachGrid.minColumnWidth].
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:my_train/screens/coach_position_screen.dart';
import 'package:my_train/theme/glass_theme.dart';
import 'package:my_train/widgets/coach_grid.dart';
import 'package:my_train/widgets/illustrated_coach.dart';

/// Real captured sequences, same fixtures the other coach tests use.
const sequences = <({String name, String value})>[
  (
    name: '12951 Rajdhani',
    value: 'ENG-EOG-B1-B2-B3-B4-B5-B6-B7-B8-B9-B10-B11-PC-H1-AE1-A1-A2-A3-A4-'
        'A5-EOG-HCP'
  ),
  (
    name: '12627 Karnataka',
    value: 'ENG-SLRD-GEN-GEN-S1-S2-S3-S4-S5-S6-S7-PC-B1-B2-B3-B4-B5-H1-A1-A2-'
        'GEN-GEN-LPR'
  ),
  (
    name: '16332 LTT',
    value: 'ENG-SLRD-GEN-GEN-S1-S2-S3-S4-S5-PC-S6-A1-A2-B1-B2-M1-M2-M3-GEN-'
        'GEN-LPR'
  ),
  // The reported one: begins with LPR, GEN, GEN, A2, A1 and carries no ENG, so
  // the grid renders a synthetic loco in slot 1.
  (
    name: '16525 CAPE SBC',
    value: 'LPR-GEN-GEN-A2-A1-H1-B5-B4-B3-B2-B1-M1-S7-S6-S5-S4-S3-S2-S1-GEN-'
        'GEN-SLRD'
  ),
];

/// A deliberately short rake. The grid must not assume a row count — an 8-coach
/// train is two rows, not five.
const String shortRake = 'ENG-SLRD-GEN-S1-S2-B1-A1-LPR';

Widget host(String coachPosition, double scale, {bool dark = true}) {
  return ProviderScope(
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
              .copyWith(textScaler: TextScaler.linear(scale)),
          child: CoachPositionScreen(
            // KEYED BY THE SEQUENCE, WHICH THE SWEEPS BELOW DEPEND ON.
            // CoachPositionScreen parses its rake in `initState` and has no
            // didUpdateWidget — correct for production, where it is always pushed
            // fresh. But it means re-pumping the same widget type with a different
            // sequence reuses the existing State and keeps the OLD rake, so a loop
            // that pumps four sequences was silently measuring the first one four
            // times. (The strip test this file supersedes had exactly that flaw.)
            // A distinct key forces a new State per sequence.
            key: ValueKey(coachPosition),
            trainNumber: '16525',
            trainName: 'CAPE SBC EXPRESS',
            coachPosition: coachPosition,
          ),
        ),
      ),
    ),
  );
}

/// Tiles whose centres share a y — i.e. one row of the grid.
int _columnsInFirstRow(WidgetTester tester) {
  final tiles = find.byType(CoachCarWidget);
  final n = tiles.evaluate().length;
  expect(n, greaterThan(0), reason: 'no tiles were built');

  final firstTop = tester.getRect(tiles.first).top;
  var count = 0;
  for (var i = 0; i < n; i++) {
    if ((tester.getRect(tiles.at(i)).top - firstTop).abs() < 0.5) count++;
  }
  return count;
}

void main() {
  // 393dp is the reported device (realme X7 5G / Pixel 7). 320 is the narrowest
  // layout iOS still ships, which is where a fixed box bites hardest.
  const widths = <({double w, String name})>[
    (w: 320, name: 'iPhone SE'),
    (w: 393, name: 'realme X7 5G'),
  ];

  // 1.0 is the default; 1.3 and 1.5 are common Android "large"/"larger" steps;
  // 2.0 is Android's maximum and the value that overflowed by 5dp; 3.0 stands in
  // for iOS accessibility sizes, well past anything the cap allows through.
  const scales = <double>[1.0, 1.3, 1.5, 2.0, 3.0];

  group('no tile clips its label', () {
    for (final d in widths) {
      for (final scale in scales) {
        testWidgets('${d.name} at ${scale}x', (tester) async {
          // Tall, because the grid wraps: five rows of coaches plus the detail
          // card and the disclaimer need the room, and a vertical overflow of the
          // PAGE would mask what is being measured.
          tester.view.physicalSize = Size(d.w, 2400);
          tester.view.devicePixelRatio = 1.0;
          addTearDown(tester.view.reset);

          for (final seq in sequences) {
            await tester.pumpWidget(host(seq.value, scale));
            await tester.pump(const Duration(milliseconds: 600));

            expect(tester.takeException(), isNull,
                reason: 'the grid overflowed on ${seq.name} at ${scale}x — a '
                    'fixed-height tile cannot hold scaled text');
          }
        });
      }
    }
  });

  // ---------------------------------------------------------------------------
  // Wrap density
  // ---------------------------------------------------------------------------
  group('wrap density', () {
    test('the column rule is stated in one place and is arithmetic', () {
      // Documents the threshold so the two widget tests below read as
      // consequences rather than as magic numbers. A card at 16dp screen margins
      // with 14dp internal padding leaves width - 60 for the grid.
      expect(CoachGrid.columnsFor(393 - 60), 5,
          reason: '333dp / 5 = 66.6dp per column, comfortably over the floor');
      expect(CoachGrid.columnsFor(320 - 60), 4,
          reason: '260dp / 5 = 52dp, under the '
              '${CoachGrid.minColumnWidth}dp floor, so it must drop to 4');
      // The boundary itself.
      expect(CoachGrid.columnsFor(CoachGrid.minColumnWidth * 5), 5);
      expect(CoachGrid.columnsFor(CoachGrid.minColumnWidth * 5 - 1), 4);
    });

    test('a wide surface adds columns instead of stretching the carriages', () {
      // THE TABLET/LANDSCAPE CASE, caught in the 1500dp golden: five columns of
      // a 1440dp grid are 288dp each, and the car's height is clamped at
      // CoachCarMetrics.maxBodyHeight, so each carriage drew at roughly 8:1
      // instead of the reference design's 2:1 — a stretched sausage on wheels.
      expect(CoachGrid.columnsFor(1440), greaterThan(CoachGrid.preferredColumns));

      // Whatever the width, a column never exceeds the cap...
      for (final available in [270.0, 333.0, 500.0, 800.0, 1440.0, 2600.0]) {
        final w = available / CoachGrid.columnsFor(available);
        expect(w, lessThanOrEqualTo(CoachGrid.maxColumnWidth + 0.01),
            reason: '${available}dp gave a ${w.toStringAsFixed(1)}dp column');
        // ...nor drops under the floor, which is what a careless fix breaks:
        // dividing by the number of capped columns that FIT hands them the
        // remainder and busts the cap, and over-correcting busts the floor.
        expect(w, greaterThanOrEqualTo(CoachGrid.minColumnWidth - 0.01),
            reason: '${available}dp gave a ${w.toStringAsFixed(1)}dp column');
      }

      // ...and the cap is exactly where a 2:1 body meets the height clamp, so a
      // capped column draws a carriage at its intended proportions rather than
      // at whatever the clamp leaves.
      final tile = CoachGrid.maxColumnWidth - CoachGrid.columnInset;
      expect(CoachCarMetrics.bodyHeightFor(tile),
          moreOrLessEquals(tile / CoachCarMetrics.bodyAspect, epsilon: 0.01));
    });

    testWidgets('5 per row on the realme X7 at 393dp', (tester) async {
      tester.view.physicalSize = const Size(393, 2400);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      await tester.pumpWidget(host(sequences.last.value, 1.0));
      await tester.pump(const Duration(milliseconds: 600));

      expect(_columnsInFirstRow(tester), 5,
          reason: 'the spec asks for 5 per row on a typical phone');
    });

    testWidgets('4 per row at 320dp, rather than crowding to 5', (tester) async {
      tester.view.physicalSize = const Size(320, 2400);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      await tester.pumpWidget(host(sequences.last.value, 1.0));
      await tester.pump(const Duration(milliseconds: 600));

      expect(_columnsInFirstRow(tester), 4,
          reason: 'five columns at 320dp give ~47dp each, which crowds a '
              '4-character code');
    });

    testWidgets('a column is never narrower than the floor', (tester) async {
      for (final d in widths) {
        tester.view.physicalSize = Size(d.w, 2400);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.reset);

        await tester.pumpWidget(host(sequences.last.value, 1.0));
        await tester.pump(const Duration(milliseconds: 600));

        final tile = tester.getRect(find.byType(CoachCarWidget).first);
        expect(
          tile.width + CoachGrid.columnInset,
          greaterThanOrEqualTo(CoachGrid.minColumnWidth - 0.5),
          reason: 'on ${d.name} a column came out at '
              '${tile.width.toStringAsFixed(1)}dp, under the floor',
        );
      }
    });
  });

  // ---------------------------------------------------------------------------
  // Variable rake length
  // ---------------------------------------------------------------------------
  group('variable coach counts', () {
    testWidgets('an 8-coach rake wraps to 2 rows, a 23-tile rake to 5',
        (tester) async {
      // No fixed row count anywhere: the grid chunks whatever it is given.
      tester.view.physicalSize = const Size(393, 2400);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      await tester.pumpWidget(host(shortRake, 1.0));
      await tester.pump(const Duration(milliseconds: 600));
      expect(find.byType(CoachCarWidget), findsNWidgets(8),
          reason: 'this rake names its own ENG, so no loco is synthesised');
      expect(
        find.descendant(
            of: find.byType(CoachGrid), matching: find.byType(CoachTrackLine)),
        findsNWidgets(2),
        reason: '8 tiles at 5 per row is 2 rows',
      );

      await tester.pumpWidget(host(sequences.last.value, 1.0));
      await tester.pump(const Duration(milliseconds: 600));
      expect(find.byType(CoachCarWidget), findsNWidgets(23));
      expect(
        find.descendant(
            of: find.byType(CoachGrid), matching: find.byType(CoachTrackLine)),
        findsNWidgets(5),
      );
    });
  });

  // ---------------------------------------------------------------------------
  // The cap is local
  // ---------------------------------------------------------------------------
  testWidgets('the cap holds the grid steady while the rest of the screen grows',
      (tester) async {
    // The ceiling is deliberately local. A screen-wide clamp would defeat the
    // point of the setting; the detail text below the grid must still scale, and
    // does, because only the tiles are wrapped.
    tester.view.physicalSize = const Size(393, 2400);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(host(sequences.last.value, 1.0));
    await tester.pump(const Duration(milliseconds: 600));
    final smallTile = tester.getRect(find.byType(CoachCarWidget).first);
    final smallDetail = tester.getRect(find.textContaining('coaches').first);

    await tester.pumpWidget(host(sequences.last.value, 3.0));
    await tester.pump(const Duration(milliseconds: 600));
    tester.takeException();
    final bigTile = tester.getRect(find.byType(CoachCarWidget).first);
    final bigDetail = tester.getRect(find.textContaining('coaches').first);

    expect(bigTile.height, moreOrLessEquals(smallTile.height, epsilon: 0.5),
        reason: 'the tile grew with text scale — its slots are supposed to be '
            'fixed, with the labels scaling down inside them');
    expect(bigDetail.height, greaterThan(smallDetail.height * 1.8),
        reason: 'the text OUTSIDE the grid must still scale freely — capping it '
            'screen-wide would defeat the accessibility setting');
  });
}
