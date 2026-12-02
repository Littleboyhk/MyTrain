// The illustrated rake renders for both a short and a long train.
//
// PORTED FROM THE STRIP. This file used to check `IllustratedLoco` +
// `IllustratedCoachCar` and then DRAG the rake 1200dp sideways to reach its tail.
// Both widgets are gone, and so is the drag: the grid wraps, so the tail of a
// 23-vehicle rake is laid out from the first frame. The horizontal scroll
// assertion is inverted here — reaching LPR without touching the screen is the
// point of the redesign, so that is what is asserted.
//
// The two fixtures are kept as they were: a 6-vehicle Garib Rath, which is the
// shortest real rake in the app's data, and the 23-vehicle TVCN MYS rake the
// reference design was drawn from.
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:my_train/screens/coach_position_screen.dart';
import 'package:my_train/theme/glass_theme.dart';
import 'package:my_train/widgets/coach_grid.dart';
import 'package:my_train/widgets/illustrated_coach.dart';

Widget _buildScreen({
  required String trainNumber,
  required String trainName,
  required String coachPosition,
  required bool dark,
}) {
  return ProviderScope(
    child: MaterialApp(
      theme: ThemeData(
        brightness: dark ? Brightness.dark : Brightness.light,
        extensions: <ThemeExtension<dynamic>>[
          dark ? GlassTheme.dark : GlassTheme.light,
        ],
      ),
      home: CoachPositionScreen(
        trainNumber: trainNumber,
        trainName: trainName,
        coachPosition: coachPosition,
      ),
    ),
  );
}

/// One dashed track per row, so counting them counts rows.
final Finder _rows = find.descendant(
  of: find.byType(CoachGrid),
  matching: find.byType(CoachTrackLine),
);

void main() {
  group('Coach Illustrations - Short Rake Verification', () {
    const garibRath = 'ENG-G1-G2-G3-G4-EOG';

    for (final dark in [true, false]) {
      final theme = dark ? 'dark' : 'light';
      testWidgets('Short rake renders properly in $theme mode', (tester) async {
        tester.view.physicalSize = const Size(393, 852);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.reset);

        await tester.pumpWidget(_buildScreen(
          trainNumber: '12201',
          trainName: 'LTT KCVL GARIB RATH',
          coachPosition: garibRath,
          dark: dark,
        ));
        await tester.pump(const Duration(milliseconds: 500));

        // This rake names its own ENG, so nothing is synthesised: 6 tokens, 6
        // tiles, the first of them the locomotive.
        expect(find.byType(CoachCarWidget), findsNWidgets(6));
        expect(find.text('ENG'), findsOneWidget);

        // NO FIXED ROW COUNT. Six tiles at five per row is two rows, and the
        // second holds a single car — the grid must not pad it out to five.
        expect(_rows, findsNWidgets(2),
            reason: 'a 6-vehicle rake should occupy exactly 2 rows');

        for (final code in ['G1', 'G2', 'G3', 'G4', 'EOG']) {
          expect(find.text(code), findsOneWidget, reason: '$code is missing');
        }
      });
    }
  });

  group('Coach Illustrations - Long Rake Verification', () {
    // 23-vehicle TVCN MYS EXP rake — the one the reference design shows.
    const tvcMys = 'ENG-SLRD-GEN-GEN-S1-S2-S3-S4-S5-S6-S7-PC-B1-B2-B3-B4-B5-H1-'
        'A1-A2-GEN-GEN-LPR';

    testWidgets('the whole rake is laid out without any horizontal scrolling',
        (tester) async {
      tester.view.physicalSize = const Size(393, 852);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      await tester.pumpWidget(_buildScreen(
        trainNumber: '16316',
        trainName: 'KOCHUVELI MYS EXP',
        coachPosition: tvcMys,
        dark: true,
      ));
      await tester.pump(const Duration(milliseconds: 500));

      // THE INVERSION. The strip built about six tiles at a time and this test
      // dragged 1200dp to reach the tail. Head and tail are now both present on
      // the first frame, with no gesture in between.
      expect(find.byType(CoachCarWidget), findsNWidgets(23));
      expect(find.text('ENG'), findsOneWidget, reason: 'head of the rake');
      expect(find.text('SLRD'), findsOneWidget, reason: 'second vehicle');
      expect(find.text('LPR'), findsOneWidget,
          reason: 'the tail of a 23-vehicle rake, reached with no drag at all');
      expect(_rows, findsNWidgets(5), reason: '23 tiles at 5 per row is 5 rows');
    });

    testWidgets('a coach at the tail of the rake can be selected',
        (tester) async {
      tester.view.physicalSize = const Size(393, 852);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      await tester.pumpWidget(_buildScreen(
        trainNumber: '16316',
        trainName: 'KOCHUVELI MYS EXP',
        coachPosition: tvcMys,
        dark: true,
      ));
      await tester.pump(const Duration(milliseconds: 500));

      // LPR is the last tile of the last row. Under the strip it had to be
      // dragged into existence before it could be tapped.
      await tester.tap(find.text('LPR'));
      await tester.pump(const Duration(milliseconds: 400));
      expect(tester.takeException(), isNull);

      // The detail card below the grid is the response to the tap.
      expect(find.textContaining('LPR'), findsWidgets,
          reason: 'selecting the tail coach did not update the detail card');
    });
  });
}
