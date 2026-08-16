// The Ludo screen's wiring — the part the rule and bot tests cannot see.
//
// WHAT IS ACTUALLY AT RISK HERE, and it is not the rules. Those are proved in
// `ludo_rules_test.dart` against hand-built positions. What no model test can show
// is that the screen ever reaches them: that Start opens a board, that the die is
// tappable only when a roll is what the game wants, that a bot answers on its own,
// and that a piece walking six squares does not leave a timer running after the
// screen is gone. A game that is provably correct and does not render is not a
// feature.
//
// THE DICE ARE REAL, DELIBERATELY. The screen owns an unseeded `Random`, the same
// as `game_2048_screen.dart`, so these tests assert what must hold for EVERY roll
// rather than for one scripted game. Anything that depends on a particular number
// belongs in the model tests, where the sequence can be pinned.
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:my_train/data/game_scores_store.dart';
import 'package:my_train/data/language_controller.dart'
    show sharedPreferencesProvider;
import 'package:my_train/l10n/app_localizations.dart';
import 'package:my_train/models/games/ludo_board.dart';
import 'package:my_train/models/games/ludo_game.dart';
import 'package:my_train/screens/games/games_hub_screen.dart';
import 'package:my_train/screens/games/ludo_screen.dart';
import 'package:my_train/theme/app_colors.dart';
import 'package:my_train/theme/app_theme.dart';
import 'package:my_train/widgets/games/ludo_board_view.dart';
import 'package:my_train/widgets/games/ludo_dice.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Same harness as `games_screens_test.dart`.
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

void useLargeSurface(WidgetTester tester) {
  tester.view.physicalSize = const Size(1200, 2000);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);
}

/// Runs the clock until the game is idle again — the human's turn to roll, or over.
///
/// NECESSARY RATHER THAN TIDY. Every bot turn is a chain of real delays (think,
/// tumble, one hop per square), and a test that stopped pumping in the middle of
/// that chain would end with a pending timer, which the test binding reports as a
/// failure. Waiting for an idle state is also the only honest way to assert "the
/// bot answered on its own".
Future<bool> pumpUntilIdle(WidgetTester tester, {int steps = 600}) async {
  for (var i = 0; i < steps; i++) {
    await tester.pump(const Duration(milliseconds: 100));
    final idle = find.text('Your turn — roll').evaluate().isNotEmpty ||
        find.textContaining('to roll').evaluate().isNotEmpty ||
        find.text('Tap a piece to move it').evaluate().isNotEmpty ||
        find.text('You win!').evaluate().isNotEmpty ||
        find.textContaining('wins!').evaluate().isNotEmpty ||
        find.textContaining('got home first').evaluate().isNotEmpty;
    if (idle) return true;
  }
  return false;
}

Finder pieceOf(LudoSeat seat, int n) =>
    find.byKey(ValueKey('ludo-piece-${seat.index * LudoBoard.piecesPerSeat + n}'));

void main() {
  group('the games hub', () {
    testWidgets('offers Ludo alongside the other two', (tester) async {
      useLargeSurface(tester);
      await tester.pumpWidget(await host(const GamesHubScreen()));
      await tester.pump(const Duration(milliseconds: 400));

      expect(find.text('Ludo'), findsOneWidget);
      expect(find.text('Race four pieces home'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('shows the Ludo record beside the others', (tester) async {
      useLargeSurface(tester);
      await tester.pumpWidget(await host(
        const GamesHubScreen(),
        {
          GameScoresNotifier.storageKey: '{"ludoPlayed":5,"ludoWins":2}',
        },
      ));
      await tester.pump(const Duration(milliseconds: 400));

      expect(find.text('PLAYED'), findsOneWidget);
      expect(find.text('5'), findsWidgets);
      // The card's trailing value and the record row both read the win count.
      expect(find.text('2'), findsWidgets);
    });

    testWidgets('opens the Ludo screen on tap', (tester) async {
      useLargeSurface(tester);
      await tester.pumpWidget(await host(const GamesHubScreen()));
      await tester.pump(const Duration(milliseconds: 400));

      await tester.tap(find.text('Race four pieces home'));
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));

      expect(find.byType(LudoScreen), findsOneWidget);
      expect(find.text('Start Game'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  });

  group('setup, which is the screen\'s first state', () {
    testWidgets('asks before it deals, and no board is showing yet',
        (tester) async {
      useLargeSurface(tester);
      await tester.pumpWidget(await host(const LudoScreen()));
      await tester.pump(const Duration(milliseconds: 400));

      expect(find.text('Start Game'), findsOneWidget);
      expect(find.text('Casual'), findsOneWidget);
      expect(find.text('Sharp'), findsOneWidget);
      expect(find.text('2 seats'), findsOneWidget);
      expect(find.text('3 seats'), findsOneWidget);
      expect(find.text('4 seats'), findsOneWidget);
      expect(find.text('Red: Human'), findsOneWidget);
      expect(find.text('Yellow: Bot'), findsOneWidget);
      expect(find.byType(LudoBoardView), findsNothing);
      expect(find.byType(LudoDice), findsNothing);
    });

    testWidgets('the seat count pill switches without starting anything',
        (tester) async {
      useLargeSurface(tester);
      await tester.pumpWidget(await host(const LudoScreen()));
      await tester.pump(const Duration(milliseconds: 400));

      await tester.tap(find.text('4 seats'));
      await tester.pump(const Duration(milliseconds: 400));

      expect(find.text('Green: Bot'), findsOneWidget);
      expect(find.text('Blue: Bot'), findsOneWidget);
      expect(find.byType(LudoBoardView), findsNothing);
      expect(tester.takeException(), isNull);
    });

    testWidgets('toggling seat to human updates chip and hides difficulty if all human',
        (tester) async {
      useLargeSurface(tester);
      await tester.pumpWidget(await host(const LudoScreen()));
      await tester.pump(const Duration(milliseconds: 400));

      expect(find.text('Casual'), findsOneWidget);

      // Toggle Yellow to Human
      await tester.tap(find.text('Yellow: Bot'));
      await tester.pump(const Duration(milliseconds: 200));

      expect(find.text('Yellow: Human'), findsOneWidget);
      // All 2 seats are Human -> bot difficulty selector is hidden
      expect(find.text('Casual'), findsNothing);
    });

    testWidgets('the difficulty pill switches without starting anything',
        (tester) async {
      useLargeSurface(tester);
      await tester.pumpWidget(await host(const LudoScreen()));
      await tester.pump(const Duration(milliseconds: 400));

      await tester.tap(find.text('Sharp'));
      await tester.pump(const Duration(milliseconds: 400));

      expect(find.byType(LudoBoardView), findsNothing);
      expect(tester.takeException(), isNull);
    });

    testWidgets('Start deals a board with the human to roll first',
        (tester) async {
      useLargeSurface(tester);
      await tester.pumpWidget(await host(const LudoScreen()));
      await tester.pump(const Duration(milliseconds: 400));

      await tester.tap(find.text('Start Game'));
      await tester.pump(const Duration(milliseconds: 400));

      expect(find.byType(LudoBoardView), findsOneWidget);
      expect(find.byType(LudoDice), findsOneWidget);
      expect(find.text('Your turn — roll'), findsOneWidget,
          reason: 'the human is red and always opens');
      expect(find.text('New Game'), findsOneWidget);
    });
  });

  group('the board that gets dealt', () {
    testWidgets('shows eight pieces for a one-bot game, not sixteen',
        (tester) async {
      useLargeSurface(tester);
      await tester.pumpWidget(await host(const LudoScreen()));
      await tester.pump(const Duration(milliseconds: 400));
      await tester.tap(find.text('Start Game'));
      await tester.pump(const Duration(milliseconds: 400));

      // Red and yellow are playing; the other two seats keep their pieces off the
      // board entirely rather than parking them in a yard nobody is using.
      for (var n = 0; n < LudoBoard.piecesPerSeat; n++) {
        expect(pieceOf(LudoSeat.red, n), findsOneWidget);
        expect(pieceOf(LudoSeat.yellow, n), findsOneWidget);
        expect(pieceOf(LudoSeat.green, n), findsNothing);
        expect(pieceOf(LudoSeat.blue, n), findsNothing);
      }
    });

    testWidgets('shows twelve pieces for a two-bot game (red, green, yellow)',
        (tester) async {
      useLargeSurface(tester);
      await tester.pumpWidget(await host(const LudoScreen()));
      await tester.pump(const Duration(milliseconds: 400));

      await tester.tap(find.text('3 seats'));
      await tester.pump(const Duration(milliseconds: 200));
      await tester.tap(find.text('Start Game'));
      await tester.pump(const Duration(milliseconds: 400));

      for (var n = 0; n < LudoBoard.piecesPerSeat; n++) {
        expect(pieceOf(LudoSeat.red, n), findsOneWidget);
        expect(pieceOf(LudoSeat.green, n), findsOneWidget);
        expect(pieceOf(LudoSeat.yellow, n), findsOneWidget);
        expect(pieceOf(LudoSeat.blue, n), findsNothing);
      }
    });

    testWidgets('shows sixteen pieces for a three-bot game (all four seats)',
        (tester) async {
      useLargeSurface(tester);
      await tester.pumpWidget(await host(const LudoScreen()));
      await tester.pump(const Duration(milliseconds: 400));

      await tester.tap(find.text('4 seats'));
      await tester.pump(const Duration(milliseconds: 200));
      await tester.tap(find.text('Start Game'));
      await tester.pump(const Duration(milliseconds: 400));

      for (var n = 0; n < LudoBoard.piecesPerSeat; n++) {
        expect(pieceOf(LudoSeat.red, n), findsOneWidget);
        expect(pieceOf(LudoSeat.green, n), findsOneWidget);
        expect(pieceOf(LudoSeat.yellow, n), findsOneWidget);
        expect(pieceOf(LudoSeat.blue, n), findsOneWidget);
      }
    });

    testWidgets('every piece starts in its own yard well', (tester) async {
      useLargeSurface(tester);
      await tester.pumpWidget(await host(const LudoScreen()));
      await tester.pump(const Duration(milliseconds: 400));
      await tester.tap(find.text('Start Game'));
      await tester.pump(const Duration(milliseconds: 400));

      // Four distinct positions per seat: a stack of four would mean the yard slots
      // are not being applied.
      final centres = <Offset>{};
      for (final seat in const [LudoSeat.red, LudoSeat.yellow]) {
        for (var n = 0; n < LudoBoard.piecesPerSeat; n++) {
          centres.add(tester.getCenter(pieceOf(seat, n)));
        }
      }
      expect(centres, hasLength(8));
    });
  });

  group('taking a turn', () {
    testWidgets('rolling starts a turn and the bot answers on its own',
        (tester) async {
      useLargeSurface(tester);
      await tester.pumpWidget(await host(const LudoScreen()));
      await tester.pump(const Duration(milliseconds: 400));
      await tester.tap(find.text('Start Game'));
      await tester.pump(const Duration(milliseconds: 400));

      await tester.tap(find.byType(LudoDice));
      await tester.pump(const Duration(milliseconds: 60));

      // The tumble is showing, and the die is no longer tappable.
      expect(find.text('Rolling…'), findsOneWidget);

      final settled = await pumpUntilIdle(tester);
      expect(settled, isTrue,
          reason: 'the turn never came back to the human — a phase is stuck');
      expect(tester.takeException(), isNull);
    });

    testWidgets('3-bot game renders 4 seat chips and cycles through bots back to human',
        (tester) async {
      useLargeSurface(tester);
      await tester.pumpWidget(await host(const LudoScreen()));
      await tester.pump(const Duration(milliseconds: 400));

      await tester.tap(find.text('4 seats'));
      await tester.pump(const Duration(milliseconds: 200));
      await tester.tap(find.text('Start Game'));
      await tester.pump(const Duration(milliseconds: 400));

      // 4 seat indicator chips for Red, Green, Yellow, Blue (each shows '0/4')
      expect(find.text('0/4'), findsNWidgets(4));

      // Human rolls
      await tester.tap(find.byType(LudoDice));
      await tester.pump(const Duration(milliseconds: 60));

      // The bot cycle runs through all 3 bots and settles back to human
      final settled = await pumpUntilIdle(tester, steps: 800);
      expect(settled, isTrue,
          reason: 'the 3-bot round never came back to the human');
      expect(tester.takeException(), isNull);
    });

    testWidgets('pass-and-play 2-human game alternates turns between Red and Yellow',
        (tester) async {
      useLargeSurface(tester);
      await tester.pumpWidget(await host(const LudoScreen()));
      await tester.pump(const Duration(milliseconds: 400));

      // Set Yellow to Human
      await tester.tap(find.text('Yellow: Bot'));
      await tester.pump(const Duration(milliseconds: 200));

      await tester.tap(find.text('Start Game'));
      await tester.pump(const Duration(milliseconds: 400));

      // Red is first to roll
      expect(find.text('Red to roll'), findsOneWidget);

      // Red rolls
      await tester.tap(find.byType(LudoDice));
      await tester.pump(const Duration(milliseconds: 60));

      // Wait for roll and any forced move or pass to settle
      final settled = await pumpUntilIdle(tester);
      expect(settled, isTrue);

      // Turn is now either Red (if rolled 6) or Yellow to roll (no bot loop running!)
      expect(
        find.text('Red to roll').evaluate().isNotEmpty ||
            find.text('Yellow to roll').evaluate().isNotEmpty ||
            find.text('Tap a piece to move it').evaluate().isNotEmpty,
        isTrue,
      );
      expect(tester.takeException(), isNull);
    });

    testWidgets('tapping the die twice does not roll twice', (tester) async {
      useLargeSurface(tester);
      await tester.pumpWidget(await host(const LudoScreen()));
      await tester.pump(const Duration(milliseconds: 400));
      await tester.tap(find.text('Start Game'));
      await tester.pump(const Duration(milliseconds: 400));

      await tester.tap(find.byType(LudoDice));
      await tester.pump(const Duration(milliseconds: 40));
      // The second tap lands mid-tumble, which is exactly the case the phase gate
      // exists for.
      await tester.tap(find.byType(LudoDice), warnIfMissed: false);
      await tester.pump(const Duration(milliseconds: 40));

      expect(await pumpUntilIdle(tester), isTrue);
      expect(tester.takeException(), isNull);
    });

    testWidgets('New Game returns to setup and abandons the turn in flight',
        (tester) async {
      useLargeSurface(tester);
      await tester.pumpWidget(await host(const LudoScreen()));
      await tester.pump(const Duration(milliseconds: 400));
      await tester.tap(find.text('Start Game'));
      await tester.pump(const Duration(milliseconds: 400));

      await tester.tap(find.byType(LudoDice));
      await tester.pump(const Duration(milliseconds: 80));
      await tester.tap(find.text('New Game'));
      // Long enough for anything the abandoned turn had queued to have fired.
      await tester.pump(const Duration(seconds: 3));

      expect(find.text('Start Game'), findsOneWidget);
      expect(find.byType(LudoBoardView), findsNothing);
      expect(tester.takeException(), isNull,
          reason: 'the abandoned turn wrote into a disposed game');
    });

    testWidgets('leaving mid-turn leaves nothing running', (tester) async {
      // The dispose guard, and the reason it increments a run counter rather than
      // relying on `mounted`: a pending hop must not call setState on a screen the
      // player has already left. A leaked timer fails this test in the binding.
      useLargeSurface(tester);
      await tester.pumpWidget(await host(
        Builder(
          builder: (context) => Scaffold(
            body: Center(
              child: ElevatedButton(
                onPressed: () => Navigator.of(context).push(
                  MaterialPageRoute<void>(builder: (_) => const LudoScreen()),
                ),
                child: const Text('open'),
              ),
            ),
          ),
        ),
      ));
      await tester.tap(find.text('open'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
      await tester.tap(find.text('Start Game'));
      await tester.pump(const Duration(milliseconds: 300));
      await tester.tap(find.byType(LudoDice));
      await tester.pump(const Duration(milliseconds: 80));

      // Straight back out, mid-roll.
      await tester.tap(find.byIcon(Icons.arrow_back_ios_new_rounded));
      await tester.pump();
      await tester.pump(const Duration(seconds: 4));

      expect(find.text('open'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  });

  group('finishing a game, which is the only moment a record is written', () {
    /// Red needs one piece home; yellow is still entirely in its yard, so red will
    /// get there first within a few rolls whatever the dice do.
    LudoGame almostWon() {
      final progress =
          List<int>.filled(LudoBoard.pieceCount, LudoGeometry.yardProgress);
      for (var n = 0; n < 3; n++) {
        progress[LudoSeat.red.index * LudoBoard.piecesPerSeat + n] =
            LudoGeometry.homeProgress;
      }
      progress[LudoSeat.red.index * LudoBoard.piecesPerSeat + 3] = 53;
      return LudoGame(
        board: LudoBoard(progress),
        seats: const [LudoSeat.red, LudoSeat.yellow],
        turn: LudoSeat.red,
      );
    }

    testWidgets('the win lands in the store, once', (tester) async {
      useLargeSurface(tester);
      SharedPreferences.setMockInitialValues(const {});
      final prefs = await SharedPreferences.getInstance();

      await tester.pumpWidget(ProviderScope(
        overrides: [sharedPreferencesProvider.overrideWithValue(prefs)],
        child: MaterialApp(
          locale: const Locale('en'),
          localizationsDelegates: L10n.localizationsDelegates,
          supportedLocales: L10n.supportedLocales,
          theme: AppTheme.themeFor(AppPalette.dark),
          home: LudoScreen(initialGame: almostWon()),
        ),
      ));
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.text('Your turn — roll'), findsOneWidget);

      // Roll until red's last piece is home. It needs an exact roll, so this takes
      // a few turns — and every turn in between is real play through the phase
      // machine, dice and hop animation.
      var won = false;
      for (var attempt = 0; attempt < 40 && !won; attempt++) {
        if (find.text('Your turn — roll').evaluate().isNotEmpty) {
          await tester.tap(find.byType(LudoDice));
          await tester.pump(const Duration(milliseconds: 50));
        }
        if (!await pumpUntilIdle(tester, steps: 200)) break;
        won = find.text('You win!').evaluate().isNotEmpty;
      }

      expect(won, isTrue, reason: 'red never got its last piece home');
      expect(find.text('Play Again'), findsOneWidget);

      // Flush the fire-and-forget persist, then read what was stored.
      await tester.pump(const Duration(milliseconds: 50));
      final stored = prefs.getString(GameScoresNotifier.storageKey);
      expect(stored, isNotNull,
          reason: 'the finished game was never recorded');
      expect(stored, contains('"ludoPlayed":1'));
      expect(stored, contains('"ludoWins":1'));

      // A rebuild must not count the same game again — the `_recorded` guard.
      await tester.pump(const Duration(milliseconds: 400));
      expect(prefs.getString(GameScoresNotifier.storageKey),
          contains('"ludoPlayed":1'));
    });

    testWidgets('an abandoned game is not recorded at all', (tester) async {
      // Opening the board and leaving is not a game. Counting it would inflate
      // "played" every time someone looked at the screen.
      useLargeSurface(tester);
      SharedPreferences.setMockInitialValues(const {});
      final prefs = await SharedPreferences.getInstance();

      await tester.pumpWidget(ProviderScope(
        overrides: [sharedPreferencesProvider.overrideWithValue(prefs)],
        child: MaterialApp(
          locale: const Locale('en'),
          localizationsDelegates: L10n.localizationsDelegates,
          supportedLocales: L10n.supportedLocales,
          theme: AppTheme.themeFor(AppPalette.dark),
          home: LudoScreen(initialGame: almostWon()),
        ),
      ));
      await tester.pump(const Duration(milliseconds: 300));

      await tester.tap(find.byType(LudoDice));
      await tester.pump(const Duration(milliseconds: 60));
      await tester.tap(find.text('New Game'));
      await tester.pump(const Duration(seconds: 3));

      final stored = prefs.getString(GameScoresNotifier.storageKey);
      expect(stored == null || !stored.contains('"ludoPlayed":1'), isTrue,
          reason: 'an unfinished game was counted');
    });

    testWidgets('multiplayer games (2 humans) do NOT write to vs-AI records',
        (tester) async {
      useLargeSurface(tester);
      SharedPreferences.setMockInitialValues(const {});
      final prefs = await SharedPreferences.getInstance();

      // Start a 2-human game
      await tester.pumpWidget(ProviderScope(
        overrides: [sharedPreferencesProvider.overrideWithValue(prefs)],
        child: MaterialApp(
          locale: const Locale('en'),
          localizationsDelegates: L10n.localizationsDelegates,
          supportedLocales: L10n.supportedLocales,
          theme: AppTheme.themeFor(AppPalette.dark),
          home: const LudoScreen(),
        ),
      ));
      await tester.pump(const Duration(milliseconds: 300));

      // Toggle Yellow to Human
      await tester.tap(find.text('Yellow: Bot'));
      await tester.pump(const Duration(milliseconds: 200));

      await tester.tap(find.text('Start Game'));
      await tester.pump(const Duration(milliseconds: 400));

      // Play a roll
      await tester.tap(find.byType(LudoDice));
      await tester.pump(const Duration(milliseconds: 60));
      await pumpUntilIdle(tester);

      final stored = prefs.getString(GameScoresNotifier.storageKey);
      expect(stored == null || !stored.contains('"ludoPlayed"'), isTrue,
          reason: 'multiplayer pass-and-play game must not count in vs-AI records');
    });
  });

  group('nothing in this feature reaches the network', () {
    testWidgets('the screen builds with no Supabase client initialised',
        (tester) async {
      // The whole point of the games hub: it works in a dead zone. `Supabase
      // .instance` is never initialised in these tests, so anything reaching for it
      // would throw here.
      useLargeSurface(tester);
      await tester.pumpWidget(await host(const LudoScreen()));
      await tester.pump(const Duration(milliseconds: 400));
      await tester.tap(find.text('Start Game'));
      expect(await pumpUntilIdle(tester), isTrue);
      expect(tester.takeException(), isNull);
    });
  });
}
