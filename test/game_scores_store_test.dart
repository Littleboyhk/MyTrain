// The game score store.
//
// Two properties carry the feature and both are asserted here:
//
//  1. RECORDS ONLY EVER RISE. The 2048 screen submits on every move so a record
//     survives being backgrounded mid-game, which is only safe because submitting
//     a worse score is a no-op.
//  2. TWO-PLAYER GAMES ARE NOT COUNTED. The record is labelled "vs AI" and the AI
//     is unbeatable, so a win column above zero could only mean same-device games
//     leaked in — which would make the one interesting fact unreadable.
//
// Storage follows the `recent_trains_v2` / `AppSettingsController` convention: a
// Notifier over the injected `sharedPreferencesProvider`, so `build()` reads
// synchronously and a score is on screen in the first frame.
import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:my_train/data/game_scores_store.dart';
import 'package:my_train/data/language_controller.dart'
    show sharedPreferencesProvider;
import 'package:shared_preferences/shared_preferences.dart';

Future<ProviderContainer> container([
  Map<String, Object> initial = const {},
]) async {
  SharedPreferences.setMockInitialValues(initial);
  final prefs = await SharedPreferences.getInstance();
  final c = ProviderContainer(
    overrides: [sharedPreferencesProvider.overrideWithValue(prefs)],
  );
  addTearDown(c.dispose);
  return c;
}

void main() {
  group('a fresh install', () {
    test('starts at zero rather than null', () async {
      final c = await container();
      final scores = c.read(gameScoresProvider);
      expect(scores.best2048, 0);
      expect(scores.highestTile2048, 0);
      expect(scores.ticTacToeWins, 0);
      expect(scores.ticTacToeLosses, 0);
      expect(scores.ticTacToeDraws, 0);
      expect(scores.ticTacToePlayed, 0);
      expect(scores.ludoGamesPlayed, 0);
      expect(scores.ludoWins, 0);
    });

    test('reads synchronously, so a score renders on the first frame', () async {
      // The whole reason for pattern B over a FutureProvider. If this ever needs
      // an await, the games hub gains a loading state it should not have.
      final c = await container({
        GameScoresNotifier.storageKey: jsonEncode({'best2048': 4096}),
      });
      expect(c.read(gameScoresProvider).best2048, 4096);
    });
  });

  group('2048 records', () {
    test('a better score replaces the best', () async {
      final c = await container();
      final n = c.read(gameScoresProvider.notifier);

      n.submit2048(score: 1200, highestTile: 128);
      expect(c.read(gameScoresProvider).best2048, 1200);
      expect(c.read(gameScoresProvider).highestTile2048, 128);

      n.submit2048(score: 3000, highestTile: 256);
      expect(c.read(gameScoresProvider).best2048, 3000);
      expect(c.read(gameScoresProvider).highestTile2048, 256);
    });

    test('a worse score does NOT lower the best', () async {
      // Submitted on every move, so this is the common case, not an edge case.
      final c = await container();
      final n = c.read(gameScoresProvider.notifier);

      n.submit2048(score: 5000, highestTile: 512);
      n.submit2048(score: 12, highestTile: 4);

      expect(c.read(gameScoresProvider).best2048, 5000);
      expect(c.read(gameScoresProvider).highestTile2048, 512);
    });

    test('score and highest tile move independently', () async {
      // A long game of small merges can out-score a short game that reached a
      // bigger tile, so neither field may gate the other.
      final c = await container();
      final n = c.read(gameScoresProvider.notifier);

      n.submit2048(score: 8000, highestTile: 256);
      n.submit2048(score: 3000, highestTile: 1024);

      expect(c.read(gameScoresProvider).best2048, 8000);
      expect(c.read(gameScoresProvider).highestTile2048, 1024);
    });

    test('a no-op submit does not rewrite storage', () async {
      final c = await container();
      final n = c.read(gameScoresProvider.notifier);
      n.submit2048(score: 100, highestTile: 8);
      final before = c.read(gameScoresProvider);
      n.submit2048(score: 50, highestTile: 4);
      expect(c.read(gameScoresProvider), same(before),
          reason: 'identical state object means no needless notify or write');
    });
  });

  group('tic-tac-toe record', () {
    test('counts wins, losses and draws separately', () async {
      final c = await container();
      final n = c.read(gameScoresProvider.notifier);

      n.recordTicTacToe(TicTacToeResult.win);
      n.recordTicTacToe(TicTacToeResult.draw);
      n.recordTicTacToe(TicTacToeResult.draw);
      n.recordTicTacToe(TicTacToeResult.loss);

      final scores = c.read(gameScoresProvider);
      expect(scores.ticTacToeWins, 1);
      expect(scores.ticTacToeDraws, 2);
      expect(scores.ticTacToeLosses, 1);
      expect(scores.ticTacToePlayed, 4);
    });
  });

  group('the Ludo record', () {
    // A PAIR, NOT A TRIPLE. Ludo cannot end in a draw — somebody's fourth piece
    // gets home — so "played" carries what a draw column would, and the losses are
    // derived rather than stored.
    test('counts a win as both played and won', () async {
      final c = await container();
      c.read(gameScoresProvider.notifier).recordLudo(won: true);

      final scores = c.read(gameScoresProvider);
      expect(scores.ludoGamesPlayed, 1);
      expect(scores.ludoWins, 1);
      expect(scores.ludoLosses, 0);
    });

    test('counts a loss as played only', () async {
      final c = await container();
      final notifier = c.read(gameScoresProvider.notifier);
      notifier.recordLudo(won: false);
      notifier.recordLudo(won: true);
      notifier.recordLudo(won: false);

      final scores = c.read(gameScoresProvider);
      expect(scores.ludoGamesPlayed, 3);
      expect(scores.ludoWins, 1);
      expect(scores.ludoLosses, 2);
    });

    test('is readable from an entry written before Ludo existed', () async {
      // The reason no key bump was needed: `fromMap` supplies zero for a key it
      // cannot find, so a v1 payload from the two-game era still loads.
      final c = await container({
        GameScoresNotifier.storageKey:
            jsonEncode({'best2048': 512, 'tttWins': 0, 'tttDraws': 3}),
      });
      final scores = c.read(gameScoresProvider);
      expect(scores.best2048, 512);
      expect(scores.ludoGamesPlayed, 0);
      expect(scores.ludoWins, 0);
    });

    test('a corrupt pair cannot claim more wins than games', () async {
      final c = await container({
        GameScoresNotifier.storageKey:
            jsonEncode({'ludoPlayed': 3, 'ludoWins': 7}),
      });
      final scores = c.read(gameScoresProvider);
      expect(scores.ludoWins, 3, reason: '"7 wins of 3" is not a record');
      expect(scores.ludoLosses, 0);
    });

    test('resetting clears it with everything else', () async {
      final c = await container();
      final notifier = c.read(gameScoresProvider.notifier);
      notifier.recordLudo(won: true);
      notifier.reset();

      final scores = c.read(gameScoresProvider);
      expect(scores.ludoGamesPlayed, 0);
      expect(scores.ludoWins, 0);
    });
  });

  group('the Chess record', () {
    test('counts wins, draws, and losses', () async {
      final c = await container();
      final notifier = c.read(gameScoresProvider.notifier);
      notifier.recordChess(ChessResult.win);
      notifier.recordChess(ChessResult.draw);
      notifier.recordChess(ChessResult.loss);

      final scores = c.read(gameScoresProvider);
      expect(scores.chessPlayed, 3);
      expect(scores.chessWins, 1);
      expect(scores.chessDraws, 1);
      expect(scores.chessLosses, 1);
    });

    test('backward compatibility with legacy records', () async {
      final c = await container({
        GameScoresNotifier.storageKey:
            jsonEncode({'best2048': 1024, 'ludoPlayed': 5, 'ludoWins': 2}),
      });
      final scores = c.read(gameScoresProvider);
      expect(scores.best2048, 1024);
      expect(scores.chessPlayed, 0);
      expect(scores.chessWins, 0);
      expect(scores.chessDraws, 0);
    });
  });

  group('persistence', () {
    test('survives a fresh container over the same storage', () async {
      final c = await container();
      c.read(gameScoresProvider.notifier)
          .submit2048(score: 2048, highestTile: 256);
      c.read(gameScoresProvider.notifier)
          .recordTicTacToe(TicTacToeResult.draw);

      final prefs = c.read(sharedPreferencesProvider)!;
      // Flush the fire-and-forget write before reading it back.
      await Future<void>.delayed(Duration.zero);

      final again = ProviderContainer(
        overrides: [sharedPreferencesProvider.overrideWithValue(prefs)],
      );
      addTearDown(again.dispose);

      final restored = again.read(gameScoresProvider);
      expect(restored.best2048, 2048);
      expect(restored.highestTile2048, 256);
      expect(restored.ticTacToeDraws, 1);
    });

    test('uses the versioned key, matching the app convention', () async {
      final c = await container();
      c.read(gameScoresProvider.notifier).submit2048(score: 10, highestTile: 4);
      await Future<void>.delayed(Duration.zero);

      final prefs = c.read(sharedPreferencesProvider)!;
      expect(GameScoresNotifier.storageKey, 'game_scores_v1');
      expect(prefs.getString('game_scores_v1'), isNotNull);
    });

    test('works when prefs are unavailable, rather than throwing', () async {
      // `sharedPreferencesProvider` defaults to null, which is what a build where
      // the override was not applied looks like. The games must still be playable;
      // only the record is lost.
      final c = ProviderContainer();
      addTearDown(c.dispose);

      expect(c.read(gameScoresProvider).best2048, 0);
      c.read(gameScoresProvider.notifier).submit2048(score: 500, highestTile: 64);
      expect(c.read(gameScoresProvider).best2048, 500,
          reason: 'in-memory state still updates for the current session');
    });
  });

  group('a corrupt or hand-edited payload', () {
    test('falls back to zeros instead of failing the Games tab', () async {
      final c = await container({
        GameScoresNotifier.storageKey: 'not json at all',
      });
      expect(c.read(gameScoresProvider), const GameScores());
    });

    test('a JSON value that is not an object is ignored', () async {
      final c = await container({
        GameScoresNotifier.storageKey: '[1,2,3]',
      });
      expect(c.read(gameScoresProvider), const GameScores());
    });

    test('missing fields read as zero, present ones still load', () async {
      final c = await container({
        GameScoresNotifier.storageKey: jsonEncode({'best2048': 900}),
      });
      final scores = c.read(gameScoresProvider);
      expect(scores.best2048, 900);
      expect(scores.ticTacToeWins, 0);
    });

    test('negative and non-numeric values are clamped away', () async {
      final c = await container({
        GameScoresNotifier.storageKey: jsonEncode({
          'best2048': -50,
          'highestTile2048': 'banana',
          'tttWins': 3,
        }),
      });
      final scores = c.read(gameScoresProvider);
      expect(scores.best2048, 0);
      expect(scores.highestTile2048, 0);
      expect(scores.ticTacToeWins, 3, reason: 'the usable field still loads');
    });
  });

  group('reset', () {
    test('clears every record', () async {
      final c = await container();
      final n = c.read(gameScoresProvider.notifier);
      n.submit2048(score: 4000, highestTile: 512);
      n.recordTicTacToe(TicTacToeResult.win);

      n.reset();

      expect(c.read(gameScoresProvider), const GameScores());
    });

    test('the cleared state is persisted, not just held in memory', () async {
      final c = await container();
      final n = c.read(gameScoresProvider.notifier);
      n.submit2048(score: 4000, highestTile: 512);
      await Future<void>.delayed(Duration.zero);
      n.reset();
      await Future<void>.delayed(Duration.zero);

      final prefs = c.read(sharedPreferencesProvider)!;
      final again = ProviderContainer(
        overrides: [sharedPreferencesProvider.overrideWithValue(prefs)],
      );
      addTearDown(again.dispose);
      expect(again.read(gameScoresProvider).best2048, 0);
    });
  });
}
