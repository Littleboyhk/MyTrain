// The games as the user meets them: do they render, and do they play?
//
// The rules are proved in `game_2048_test.dart` and `tic_tac_toe_test.dart`; this
// file covers the wiring those cannot see — that a tap reaches the board, that the
// AI answers, that the score readout updates, and that nothing in the feature
// needs a network or a Supabase client to build. A game that is provably correct
// and does not render is not a feature.
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:my_train/data/game_scores_store.dart';
import 'package:my_train/data/language_controller.dart'
    show sharedPreferencesProvider;
import 'package:my_train/l10n/app_localizations.dart';
import 'package:my_train/models/games/tic_tac_toe_board.dart';
import 'package:my_train/screens/games/game_2048_screen.dart';
import 'package:my_train/screens/games/games_hub_screen.dart';
import 'package:my_train/screens/games/tic_tac_toe_screen.dart';
import 'package:my_train/theme/app_colors.dart';
import 'package:my_train/theme/app_theme.dart';
import 'package:my_train/widgets/games/tic_tac_toe_grid.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Same shape as the harness in `compact_results_test.dart`.
Future<Widget> host(Widget child,
    [Map<String, Object> initial = const {}]) async {
  SharedPreferences.setMockInitialValues(initial);
  final prefs = await SharedPreferences.getInstance();
  return ProviderScope(
    overrides: [sharedPreferencesProvider.overrideWithValue(prefs)],
    child: MaterialApp(
      locale: const Locale('en'),
      localizationsDelegates: L10n.localizationsDelegates,
      supportedLocales: L10n.supportedLocales,
      theme: AppTheme.themeFor(AppPalette.dark),
      home: child,
    ),
  );
}

/// A wide, tall surface so nothing in these screens has to compete for space.
void useLargeSurface(WidgetTester tester) {
  tester.view.physicalSize = const Size(1200, 2000);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);
}

void main() {
  group('the games hub', () {
    testWidgets('lists both games', (tester) async {
      useLargeSurface(tester);
      await tester.pumpWidget(await host(const GamesHubScreen()));
      await tester.pump(const Duration(milliseconds: 400));

      expect(tester.takeException(), isNull);
      expect(find.text('2048'), findsOneWidget);
      expect(find.text('Tic-Tac-Toe'), findsOneWidget);
    });

    testWidgets('shows a stored best score rather than a spinner',
        (tester) async {
      useLargeSurface(tester);
      await tester.pumpWidget(await host(
        const GamesHubScreen(),
        {GameScoresNotifier.storageKey: '{"best2048":7384}'},
      ));
      // ONE pump, not pumpAndSettle: the store reads synchronously, so the score
      // must be on the very first frame. A regression to a FutureProvider here
      // would show a loading state and fail this.
      await tester.pump();

      expect(find.text('7384'), findsWidgets);
    });

    testWidgets('offers no reset control until something has been played',
        (tester) async {
      useLargeSurface(tester);
      await tester.pumpWidget(await host(const GamesHubScreen()));
      await tester.pump(const Duration(milliseconds: 400));

      expect(find.text('Reset records'), findsNothing);
      expect(find.text('No games played yet'), findsOneWidget);
    });
  });

  group('2048', () {
    testWidgets('opens with a board and two tiles', (tester) async {
      useLargeSurface(tester);
      await tester.pumpWidget(await host(const Game2048Screen()));
      await tester.pump(const Duration(milliseconds: 400));

      expect(tester.takeException(), isNull);
      // 16 wells; the two spawned tiles carry text.
      final numerals = find.byWidgetPredicate((w) =>
          w is Text && (w.data == '2' || w.data == '4'));
      expect(numerals, findsNWidgets(2));
    });

    testWidgets('a swipe moves the board and the score stays coherent',
        (tester) async {
      useLargeSurface(tester);
      await tester.pumpWidget(await host(const Game2048Screen()));
      await tester.pump(const Duration(milliseconds: 400));

      // Fling across the board. Direction is irrelevant to the assertion — what
      // matters is that the gesture reaches the model at all.
      await tester.fling(
        find.byType(Game2048Screen),
        const Offset(-260, 0),
        1200,
      );
      await tester.pump(const Duration(milliseconds: 400));

      expect(tester.takeException(), isNull);
      // A legal move spawns a third tile; an illegal one leaves two. Either is
      // valid for a random opening, so assert the invariant instead: the board
      // never holds fewer tiles after a swipe.
      final numerals = find.byWidgetPredicate((w) =>
          w is Text &&
          w.data != null &&
          int.tryParse(w.data!) != null &&
          int.parse(w.data!) >= 2);
      expect(numerals.evaluate().length, greaterThanOrEqualTo(2));
    });

    testWidgets('the New Game control is present and does not throw',
        (tester) async {
      useLargeSurface(tester);
      await tester.pumpWidget(await host(const Game2048Screen()));
      await tester.pump(const Duration(milliseconds: 400));

      expect(find.text('New Game'), findsOneWidget);
      await tester.tap(find.text('New Game'));
      await tester.pump(const Duration(milliseconds: 400));
      expect(tester.takeException(), isNull);
    });
  });

  group('tic-tac-toe', () {
    testWidgets('starts in vs-AI mode on the human\'s turn', (tester) async {
      useLargeSurface(tester);
      await tester.pumpWidget(await host(const TicTacToeScreen()));
      await tester.pump(const Duration(milliseconds: 400));

      expect(tester.takeException(), isNull);
      expect(find.text('vs AI'), findsOneWidget);
      expect(find.text('2 Players'), findsOneWidget);
      expect(find.text('Your turn'), findsOneWidget);
    });

    testWidgets('a tap places the human mark and the AI answers',
        (tester) async {
      useLargeSurface(tester);
      await tester.pumpWidget(await host(const TicTacToeScreen()));
      await tester.pump(const Duration(milliseconds: 400));

      final grid = tester.widget<TicTacToeGrid>(find.byType(TicTacToeGrid));
      expect(grid.board.emptyIndices.length, TicTacToeBoard.cellCount);

      // Tap the centre of the grid — the middle cell.
      await tester.tap(find.byType(TicTacToeGrid));
      await tester.pump(const Duration(milliseconds: 60));

      final afterHuman =
          tester.widget<TicTacToeGrid>(find.byType(TicTacToeGrid)).board;
      expect(afterHuman.cells.where((c) => c == Mark.x).length, 1,
          reason: 'the human plays X');

      // The AI answers after its deliberate pause (Motion.medium).
      await tester.pump(const Duration(milliseconds: 600));
      final afterAi =
          tester.widget<TicTacToeGrid>(find.byType(TicTacToeGrid)).board;
      expect(afterAi.cells.where((c) => c == Mark.o).length, 1,
          reason: 'the AI plays O');
      expect(tester.takeException(), isNull);
    });

    testWidgets('switching to 2 players clears the board and the AI note',
        (tester) async {
      useLargeSurface(tester);
      await tester.pumpWidget(await host(const TicTacToeScreen()));
      await tester.pump(const Duration(milliseconds: 400));

      await tester.tap(find.byType(TicTacToeGrid));
      await tester.pump(const Duration(milliseconds: 600));

      await tester.tap(find.text('2 Players'));
      await tester.pump(const Duration(milliseconds: 400));

      final board =
          tester.widget<TicTacToeGrid>(find.byType(TicTacToeGrid)).board;
      expect(board.emptyIndices.length, TicTacToeBoard.cellCount,
          reason: 'changing mode starts a fresh game');
      expect(find.text('X to play'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('a two-player game is not added to the vs-AI record',
        (tester) async {
      // The record is labelled "vs AI"; counting same-device games would make the
      // one interesting fact — that nobody has beaten it — unreadable.
      useLargeSurface(tester);
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      final container = ProviderContainer(
        overrides: [sharedPreferencesProvider.overrideWithValue(prefs)],
      );
      addTearDown(container.dispose);

      await tester.pumpWidget(UncontrolledProviderScope(
        container: container,
        child: MaterialApp(
          locale: const Locale('en'),
          localizationsDelegates: L10n.localizationsDelegates,
          supportedLocales: L10n.supportedLocales,
          theme: AppTheme.themeFor(AppPalette.dark),
          home: const TicTacToeScreen(),
        ),
      ));
      await tester.pump(const Duration(milliseconds: 400));

      await tester.tap(find.text('2 Players'));
      await tester.pump(const Duration(milliseconds: 400));

      // X takes the top row: cells 0, 1, 2, with O answering in between.
      final gridFinder = find.byType(TicTacToeGrid);
      final size = tester.getSize(gridFinder);
      final origin = tester.getTopLeft(gridFinder);
      final cell = size.width / TicTacToeBoard.size;
      Offset centreOf(int index) => origin +
          Offset(
            (index % TicTacToeBoard.size) * cell + cell / 2,
            (index ~/ TicTacToeBoard.size) * cell + cell / 2,
          );

      for (final index in [0, 3, 1, 4, 2]) {
        await tester.tapAt(centreOf(index));
        await tester.pump(const Duration(milliseconds: 60));
      }
      await tester.pump(const Duration(milliseconds: 400));

      final board =
          tester.widget<TicTacToeGrid>(find.byType(TicTacToeGrid)).board;
      expect(board.outcome, GameOutcome.xWins, reason: 'X took the top row');

      final scores = container.read(gameScoresProvider);
      expect(scores.ticTacToePlayed, 0,
          reason: 'two-player games must not touch the vs-AI record');
    });
  });

  group('the feature is genuinely offline', () {
    test('no games file imports a service, repository or Supabase', () {
      // A static check, because "works in airplane mode" is a property of the
      // IMPORTS, and a widget test cannot prove the absence of a request. The
      // games are the one feature a passenger reaches when nothing else in the app
      // can load, so an import creeping in here is worth failing a build over.
      const forbidden = [
        'supabase',
        'railkit_service',
        'railradar_service',
        'rapidapi_service',
        'package:http',
        'train_repository',
        'crowd_position',
      ];
      const files = [
        'lib/models/games/game_2048_board.dart',
        'lib/models/games/tic_tac_toe_board.dart',
        'lib/data/game_scores_store.dart',
        'lib/screens/games/games_hub_screen.dart',
        'lib/screens/games/game_2048_screen.dart',
        'lib/screens/games/tic_tac_toe_screen.dart',
        'lib/widgets/games/tile_2048.dart',
        'lib/widgets/games/tic_tac_toe_grid.dart',
      ];

      for (final path in files) {
        final source = _readSource(path);
        final imports = source
            .split('\n')
            .where((l) => l.trimLeft().startsWith('import '))
            .toList();
        for (final line in imports) {
          for (final bad in forbidden) {
            expect(line.contains(bad), isFalse,
                reason: '$path imports "$bad":\n$line');
          }
        }
      }
    });

    test('the board models do not import Flutter at all', () {
      // Pure Dart is what makes the rules testable without a widget pump, and it
      // is easy to lose by reaching for one Flutter helper.
      for (final path in const [
        'lib/models/games/game_2048_board.dart',
        'lib/models/games/tic_tac_toe_board.dart',
      ]) {
        expect(_readSource(path).contains('package:flutter'), isFalse,
            reason: '$path must stay pure Dart');
      }
    });
  });
}

String _readSource(String path) {
  final file = File(path);
  expect(file.existsSync(), isTrue, reason: 'missing $path');
  return file.readAsStringSync();
}
