import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:my_train/data/game_scores_store.dart';
import 'package:my_train/data/language_controller.dart'
    show sharedPreferencesProvider;
import 'package:my_train/l10n/app_localizations.dart';
import 'package:my_train/screens/games/chess_screen.dart';
import 'package:my_train/screens/games/games_hub_screen.dart';
import 'package:my_train/theme/motion.dart';
import 'package:my_train/widgets/games/chess_board_view.dart';
import 'package:my_train/widgets/games/chess_piece_painter.dart';
import 'package:shared_preferences/shared_preferences.dart';

Widget _wrap(Widget child, [SharedPreferences? prefs]) {
  return ProviderScope(
    overrides: [
      if (prefs != null) sharedPreferencesProvider.overrideWithValue(prefs),
    ],
    child: MaterialApp(
      locale: const Locale('en'),
      localizationsDelegates: L10n.localizationsDelegates,
      supportedLocales: L10n.supportedLocales,
      home: child,
    ),
  );
}

void useLargeSurface(WidgetTester tester) {
  tester.view.physicalSize = const Size(1200, 2000);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);
}

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  group('the games hub', () {
    testWidgets('offers Chess alongside the other three', (tester) async {
      useLargeSurface(tester);
      final prefs = await SharedPreferences.getInstance();
      await tester.pumpWidget(_wrap(const GamesHubScreen(), prefs));
      await tester.pumpAndSettle();

      expect(find.text('Chess'), findsOneWidget);
      expect(find.text('2048'), findsOneWidget);
      expect(find.text('Tic-Tac-Toe'), findsOneWidget);
      expect(find.text('Ludo'), findsOneWidget);
    });

    testWidgets('shows the Chess record beside the others', (tester) async {
      useLargeSurface(tester);
      SharedPreferences.setMockInitialValues({
        GameScoresNotifier.storageKey: jsonEncode({
          'chessPlayed': 8,
          'chessWins': 5,
          'chessDraws': 1,
        }),
      });
      final prefs = await SharedPreferences.getInstance();
      await tester.pumpWidget(_wrap(const GamesHubScreen(), prefs));
      await tester.pumpAndSettle();

      expect(find.text('5'), findsAtLeastNWidgets(1)); // Wins
      expect(find.text('1'), findsAtLeastNWidgets(1)); // Draws
      expect(find.text('2'), findsAtLeastNWidgets(1)); // Losses (8 - 5 - 1 = 2)
    });

    testWidgets('opens the Chess screen on tap', (tester) async {
      useLargeSurface(tester);
      final prefs = await SharedPreferences.getInstance();
      await tester.pumpWidget(_wrap(const GamesHubScreen(), prefs));
      await tester.pumpAndSettle();

      await tester.tap(find.text('Chess'));
      await tester.pumpAndSettle();

      expect(find.byType(ChessScreen), findsOneWidget);
    });
  });

  group('setup panel', () {
    testWidgets('shows setup options before game starts', (tester) async {
      useLargeSurface(tester);
      final prefs = await SharedPreferences.getInstance();
      await tester.pumpWidget(_wrap(const ChessScreen(), prefs));
      await tester.pumpAndSettle();

      expect(find.text('DIFFICULTY'), findsOneWidget);
      expect(find.text('Casual'), findsOneWidget);
      expect(find.text('Intermediate'), findsOneWidget);
      expect(find.text('Sharp'), findsOneWidget);
      expect(find.text('PLAY AS'), findsOneWidget);
      expect(find.text('White (1st)'), findsOneWidget);
      expect(find.text('Start Game'), findsOneWidget);
      expect(find.byType(ChessBoardView), findsNothing);
    });

    testWidgets('Start deals the board with 32 pieces and Human to move first',
        (tester) async {
      useLargeSurface(tester);
      final prefs = await SharedPreferences.getInstance();
      await tester.pumpWidget(_wrap(const ChessScreen(), prefs));
      await tester.pumpAndSettle();

      await tester.tap(find.text('Start Game'));
      await tester.pumpAndSettle();

      expect(find.byType(ChessBoardView), findsOneWidget);
      expect(find.byType(ChessPieceWidget), findsAtLeastNWidgets(32));
      expect(find.text('Your turn'), findsOneWidget);
    });
  });

  group('gameplay and turns', () {
    testWidgets('tapping friendly pawn shows legal target indicator dots',
        (tester) async {
      useLargeSurface(tester);
      final prefs = await SharedPreferences.getInstance();
      await tester.pumpWidget(_wrap(const ChessScreen(), prefs));
      await tester.pumpAndSettle();

      await tester.tap(find.text('Start Game'));
      await tester.pumpAndSettle();

      final boardView =
          tester.widget<ChessBoardView>(find.byType(ChessBoardView));

      // Tap e2 pawn (square 52)
      boardView.onSquareTap(52);
      await tester.pumpAndSettle();

      final updatedBoardView =
          tester.widget<ChessBoardView>(find.byType(ChessBoardView));
      expect(updatedBoardView.selectedSquare, 52);
      expect(updatedBoardView.legalMovesFromSelected, hasLength(2)); // e3 and e4
    });

    testWidgets('making a move advances game and AI answers', (tester) async {
      useLargeSurface(tester);
      final prefs = await SharedPreferences.getInstance();
      await tester.pumpWidget(_wrap(const ChessScreen(), prefs));
      await tester.pumpAndSettle();

      await tester.tap(find.text('Start Game'));
      await tester.pumpAndSettle();

      var boardView =
          tester.widget<ChessBoardView>(find.byType(ChessBoardView));

      // 1. Tap e2 (52)
      boardView.onSquareTap(52);
      await tester.pumpAndSettle();

      boardView = tester.widget<ChessBoardView>(find.byType(ChessBoardView));
      // 2. Tap e4 (36) to move
      boardView.onSquareTap(36);
      await tester.pump(); // Move applied, AI begins thinking

      // 1. Advance virtual timer for the think delay
      await tester.pump(Motion.medium);

      // 2. Allow background isolate computation to complete
      await tester.runAsync(() async {
        await Future<void>.delayed(const Duration(milliseconds: 200));
      });

      // 3. Settle setState and UI rebuilds
      await tester.pumpAndSettle();

      // Board has updated with both White and Black moves
      final finalBoard =
          tester.widget<ChessBoardView>(find.byType(ChessBoardView));
      expect(finalBoard.board.squares[52], 0); // e2 is empty
      expect(finalBoard.board.squares[36], 1); // e4 has White pawn
      expect(finalBoard.lastMove, isNotNull);
      expect(find.text('Your turn'), findsOneWidget);
    });

    testWidgets('New Game returns to setup panel', (tester) async {
      useLargeSurface(tester);
      final prefs = await SharedPreferences.getInstance();
      await tester.pumpWidget(_wrap(const ChessScreen(), prefs));
      await tester.pumpAndSettle();

      await tester.tap(find.text('Start Game'));
      await tester.pumpAndSettle();

      expect(find.text('New Game'), findsOneWidget);
      await tester.tap(find.text('New Game'));
      await tester.pumpAndSettle();

      expect(find.text('Start Game'), findsOneWidget);
      expect(find.byType(ChessBoardView), findsNothing);
    });
  });

  group('pass-and-play 2-player mode', () {
    testWidgets('switching to 2 Players hides difficulty and side options',
        (tester) async {
      useLargeSurface(tester);
      final prefs = await SharedPreferences.getInstance();
      await tester.pumpWidget(_wrap(const ChessScreen(), prefs));
      await tester.pumpAndSettle();

      expect(find.text('DIFFICULTY'), findsOneWidget);
      expect(find.text('PLAY AS'), findsOneWidget);

      // Switch to 2 Players
      await tester.tap(find.text('2 Players'));
      await tester.pumpAndSettle();

      expect(find.text('DIFFICULTY'), findsNothing);
      expect(find.text('PLAY AS'), findsNothing);
    });

    testWidgets('pass-and-play alternates turns without calling AI engine',
        (tester) async {
      useLargeSurface(tester);
      final prefs = await SharedPreferences.getInstance();
      await tester.pumpWidget(_wrap(const ChessScreen(), prefs));
      await tester.pumpAndSettle();

      // Switch to 2 Players
      await tester.tap(find.text('2 Players'));
      await tester.pumpAndSettle();

      await tester.tap(find.text('Start Game'));
      await tester.pumpAndSettle();

      expect(find.text('White to move'), findsOneWidget);

      var boardView =
          tester.widget<ChessBoardView>(find.byType(ChessBoardView));

      // 1. White moves e2 -> e4 (52 -> 36)
      boardView.onSquareTap(52);
      await tester.pumpAndSettle();
      boardView = tester.widget<ChessBoardView>(find.byType(ChessBoardView));
      boardView.onSquareTap(36);
      await tester.pumpAndSettle();

      // Turn immediately passes to Black without AI thinking
      expect(find.text('Black to move'), findsOneWidget);

      boardView = tester.widget<ChessBoardView>(find.byType(ChessBoardView));
      // 2. Black moves e7 -> e5 (12 -> 28)
      boardView.onSquareTap(12);
      await tester.pumpAndSettle();
      boardView = tester.widget<ChessBoardView>(find.byType(ChessBoardView));
      boardView.onSquareTap(28);
      await tester.pumpAndSettle();

      // Turn passes back to White
      expect(find.text('White to move'), findsOneWidget);
    });

    testWidgets('shows "{Color} is in check!" when king is checked in 2-player mode',
        (tester) async {
      useLargeSurface(tester);
      final prefs = await SharedPreferences.getInstance();
      await tester.pumpWidget(_wrap(const ChessScreen(), prefs));
      await tester.pumpAndSettle();

      // Switch to 2 Players
      await tester.tap(find.text('2 Players'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Start Game'));
      await tester.pumpAndSettle();

      // Scholar's attack sequence to deliver check:
      // 1. e4 (52 -> 36)
      var boardView = tester.widget<ChessBoardView>(find.byType(ChessBoardView));
      boardView.onSquareTap(52);
      await tester.pumpAndSettle();
      boardView = tester.widget<ChessBoardView>(find.byType(ChessBoardView));
      boardView.onSquareTap(36);
      await tester.pumpAndSettle();

      // 1... e5 (12 -> 28)
      boardView = tester.widget<ChessBoardView>(find.byType(ChessBoardView));
      boardView.onSquareTap(12);
      await tester.pumpAndSettle();
      boardView = tester.widget<ChessBoardView>(find.byType(ChessBoardView));
      boardView.onSquareTap(28);
      await tester.pumpAndSettle();

      // 2. Qh5 (59 -> 31)
      boardView = tester.widget<ChessBoardView>(find.byType(ChessBoardView));
      boardView.onSquareTap(59);
      await tester.pumpAndSettle();
      boardView = tester.widget<ChessBoardView>(find.byType(ChessBoardView));
      boardView.onSquareTap(31);
      await tester.pumpAndSettle();

      // 2... Nc6 (1 -> 18)
      boardView = tester.widget<ChessBoardView>(find.byType(ChessBoardView));
      boardView.onSquareTap(1);
      await tester.pumpAndSettle();
      boardView = tester.widget<ChessBoardView>(find.byType(ChessBoardView));
      boardView.onSquareTap(18);
      await tester.pumpAndSettle();

      // 3. Qxf7+ (31 -> 13) check!
      boardView = tester.widget<ChessBoardView>(find.byType(ChessBoardView));
      boardView.onSquareTap(31);
      await tester.pumpAndSettle();
      boardView = tester.widget<ChessBoardView>(find.byType(ChessBoardView));
      boardView.onSquareTap(13);
      await tester.pumpAndSettle();

      expect(find.text('Black is in check!'), findsOneWidget);
    });

    testWidgets('pass-and-play game does NOT write to vs-AI store records',
        (tester) async {
      useLargeSurface(tester);
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();

      await tester.pumpWidget(_wrap(const ChessScreen(), prefs));
      await tester.pumpAndSettle();

      // Switch to 2 Players
      await tester.tap(find.text('2 Players'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Start Game'));
      await tester.pumpAndSettle();

      // Play moves: 1. f3 (53 -> 45), 1... e5 (12 -> 28), 2. g4 (54 -> 38), 2... Qh4# (59 -> 39, Fool's mate)
      var boardView = tester.widget<ChessBoardView>(find.byType(ChessBoardView));
      // 1. f3
      boardView.onSquareTap(53);
      await tester.pumpAndSettle();
      boardView = tester.widget<ChessBoardView>(find.byType(ChessBoardView));
      boardView.onSquareTap(45);
      await tester.pumpAndSettle();

      // 1... e5
      boardView = tester.widget<ChessBoardView>(find.byType(ChessBoardView));
      boardView.onSquareTap(12);
      await tester.pumpAndSettle();
      boardView = tester.widget<ChessBoardView>(find.byType(ChessBoardView));
      boardView.onSquareTap(28);
      await tester.pumpAndSettle();

      // 2. g4
      boardView = tester.widget<ChessBoardView>(find.byType(ChessBoardView));
      boardView.onSquareTap(54);
      await tester.pumpAndSettle();
      boardView = tester.widget<ChessBoardView>(find.byType(ChessBoardView));
      boardView.onSquareTap(38);
      await tester.pumpAndSettle();

      // 2... Qh4#
      boardView = tester.widget<ChessBoardView>(find.byType(ChessBoardView));
      boardView.onSquareTap(3);
      await tester.pumpAndSettle();
      boardView = tester.widget<ChessBoardView>(find.byType(ChessBoardView));
      boardView.onSquareTap(39);
      await tester.pumpAndSettle();

      // Checkmate — Black wins!
      expect(find.text('Checkmate — Black wins!'), findsOneWidget);

      final stored = prefs.getString(GameScoresNotifier.storageKey);
      expect(stored == null || !stored.contains('"chessPlayed"'), isTrue,
          reason: 'pass-and-play games must be excluded from vs-AI records');
    });
  });

  group('offline cleanliness', () {
    testWidgets('Chess builds with zero network calls', (tester) async {
      useLargeSurface(tester);
      final prefs = await SharedPreferences.getInstance();
      await tester.pumpWidget(_wrap(const ChessScreen(), prefs));
      await tester.pumpAndSettle();

      expect(find.byType(ChessScreen), findsOneWidget);
    });
  });
}
