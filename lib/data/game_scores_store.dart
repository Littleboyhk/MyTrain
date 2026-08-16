import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'language_controller.dart' show sharedPreferencesProvider;

/// Everything the games remember between launches.
///
/// LOCAL ONLY, AND THAT IS THE FEATURE. The games exist for the stretches of a
/// journey where there is no signal, so nothing here may depend on reaching
/// anything: no Supabase table, no sync, no network of any kind. One
/// `shared_preferences` string is the whole persistence story, which is also why
/// it keeps working in airplane mode.
@immutable
class GameScores {
  const GameScores({
    this.best2048 = 0,
    this.highestTile2048 = 0,
    this.ticTacToeWins = 0,
    this.ticTacToeLosses = 0,
    this.ticTacToeDraws = 0,
    this.ludoGamesPlayed = 0,
    this.ludoWins = 0,
    this.chessPlayed = 0,
    this.chessWins = 0,
    this.chessDraws = 0,
  });

  /// Highest 2048 score ever reached on this device.
  final int best2048;

  /// Largest tile ever formed. Tracked separately because it is the achievement
  /// a 2048 player actually talks about, and a high score can be luck-inflated by
  /// a long tail of small merges.
  final int highestTile2048;

  /// Record against the AI ONLY. Two-player games are deliberately not counted —
  /// see [GameScoresNotifier.recordTicTacToe].
  final int ticTacToeWins;
  final int ticTacToeLosses;
  final int ticTacToeDraws;

  /// Ludo games finished, and how many of them the player won.
  ///
  /// A PAIR RATHER THAN WIN/LOSS/DRAW, because Ludo cannot be drawn — every game
  /// ends with somebody's fourth piece home — so "played" carries the information
  /// a draw column would. Deliberately NOT split by bot count or difficulty:
  /// splitting a record four ways before the feature has any history makes every
  /// number small and says less than one honest pair.
  final int ludoGamesPlayed;
  final int ludoWins;

  /// Chess games finished against the AI.
  final int chessPlayed;
  final int chessWins;
  final int chessDraws;

  int get ludoLosses => ludoGamesPlayed - ludoWins;

  int get ticTacToePlayed => ticTacToeWins + ticTacToeLosses + ticTacToeDraws;

  int get chessLosses => (chessPlayed - chessWins - chessDraws).clamp(0, chessPlayed);

  GameScores copyWith({
    int? best2048,
    int? highestTile2048,
    int? ticTacToeWins,
    int? ticTacToeLosses,
    int? ticTacToeDraws,
    int? ludoGamesPlayed,
    int? ludoWins,
    int? chessPlayed,
    int? chessWins,
    int? chessDraws,
  }) =>
      GameScores(
        best2048: best2048 ?? this.best2048,
        highestTile2048: highestTile2048 ?? this.highestTile2048,
        ticTacToeWins: ticTacToeWins ?? this.ticTacToeWins,
        ticTacToeLosses: ticTacToeLosses ?? this.ticTacToeLosses,
        ticTacToeDraws: ticTacToeDraws ?? this.ticTacToeDraws,
        ludoGamesPlayed: ludoGamesPlayed ?? this.ludoGamesPlayed,
        ludoWins: ludoWins ?? this.ludoWins,
        chessPlayed: chessPlayed ?? this.chessPlayed,
        chessWins: chessWins ?? this.chessWins,
        chessDraws: chessDraws ?? this.chessDraws,
      );

  Map<String, dynamic> toMap() => {
        'best2048': best2048,
        'highestTile2048': highestTile2048,
        'tttWins': ticTacToeWins,
        'tttLosses': ticTacToeLosses,
        'tttDraws': ticTacToeDraws,
        'ludoPlayed': ludoGamesPlayed,
        'ludoWins': ludoWins,
        'chessPlayed': chessPlayed,
        'chessWins': chessWins,
        'chessDraws': chessDraws,
      };

  /// Reads a stored map, clamping negatives away.
  ///
  /// A hand-edited or truncated preference yields zeros for the fields it cannot
  /// supply rather than failing the whole load — a lost high score is a small
  /// disappointment, an unopenable Games tab is a bug. That tolerance is also why
  /// adding Ludo needed NO key bump: an entry written before this feature existed
  /// simply has no `ludo*` keys and reads back as zero.
  static GameScores fromMap(Map<String, dynamic> m) {
    int read(String key) {
      final v = m[key];
      final n = v is num ? v.toInt() : int.tryParse('${v ?? ''}');
      return (n == null || n < 0) ? 0 : n;
    }

    final played = read('ludoPlayed');
    final won = read('ludoWins');
    final cPlayed = read('chessPlayed');
    final cWon = read('chessWins');
    final cDraws = read('chessDraws');

    return GameScores(
      best2048: read('best2048'),
      highestTile2048: read('highestTile2048'),
      ticTacToeWins: read('tttWins'),
      ticTacToeLosses: read('tttLosses'),
      ticTacToeDraws: read('tttDraws'),
      ludoGamesPlayed: played,
      // Wins can never exceed games played. Clamping here rather than trusting the
      // file keeps a corrupt pair from rendering "7 wins of 3".
      ludoWins: won > played ? played : won,
      chessPlayed: cPlayed,
      chessWins: cWon > cPlayed ? cPlayed : cWon,
      chessDraws: (cWon + cDraws) > cPlayed ? (cPlayed - cWon).clamp(0, cPlayed) : cDraws,
    );
  }

  @override
  bool operator ==(Object other) =>
      other is GameScores &&
      other.best2048 == best2048 &&
      other.highestTile2048 == highestTile2048 &&
      other.ticTacToeWins == ticTacToeWins &&
      other.ticTacToeLosses == ticTacToeLosses &&
      other.ticTacToeDraws == ticTacToeDraws &&
      other.ludoGamesPlayed == ludoGamesPlayed &&
      other.ludoWins == ludoWins &&
      other.chessPlayed == chessPlayed &&
      other.chessWins == chessWins &&
      other.chessDraws == chessDraws;

  @override
  int get hashCode => Object.hash(
        best2048,
        highestTile2048,
        ticTacToeWins,
        ticTacToeLosses,
        ticTacToeDraws,
        ludoGamesPlayed,
        ludoWins,
        chessPlayed,
        chessWins,
        chessDraws,
      );
}

/// Persisted game records.
///
/// Follows the same shape as [recentTrainsProvider] and the app settings
/// controller: a [Notifier] over the [sharedPreferencesProvider] injected in
/// `main()`, so [build] can read synchronously and a score renders on the FIRST
/// frame. A `FutureProvider` here would put a loading spinner over a 4x4 grid,
/// which is a worse trade than reading one short string at startup.
final gameScoresProvider =
    NotifierProvider<GameScoresNotifier, GameScores>(GameScoresNotifier.new);

class GameScoresNotifier extends Notifier<GameScores> {
  /// Versioned like `recent_trains_v2` and `saved_pnrs_v1`, so a future shape
  /// change can bump rather than migrate.
  static const String storageKey = 'game_scores_v1';

  SharedPreferences? get _prefs => ref.read(sharedPreferencesProvider);

  @override
  GameScores build() {
    final raw = _prefs?.getString(storageKey);
    if (raw == null || raw.trim().isEmpty) return const GameScores();
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! Map) return const GameScores();
      return GameScores.fromMap(decoded.cast<String, dynamic>());
    } catch (e) {
      // Corrupt payload: start from zero rather than failing the Games tab.
      debugPrint('[GameScores] could not read stored scores: $e');
      return const GameScores();
    }
  }

  /// Records the end of a 2048 game.
  ///
  /// MONOTONIC BY CONSTRUCTION. Both fields only ever rise, so calling this
  /// mid-game — which the screen does on every merge, to keep the "BEST" readout
  /// live — cannot walk a record backwards. That also makes it safe to call when
  /// the app is backgrounded at an arbitrary moment.
  void submit2048({required int score, required int highestTile}) {
    final next = state.copyWith(
      best2048: score > state.best2048 ? score : state.best2048,
      highestTile2048:
          highestTile > state.highestTile2048 ? highestTile : state.highestTile2048,
    );
    if (next == state) return;
    state = next;
    _persist(next);
  }

  /// Records one finished game against the AI.
  ///
  /// TWO-PLAYER RESULTS ARE NOT RECORDED, and the screen does not call this for
  /// them. A record labelled "vs AI" that quietly counts games where a friend
  /// took the other side describes nothing: the AI is unbeatable, so a win column
  /// above zero would only ever mean two-player games leaked in, and the one
  /// genuinely interesting fact — that nobody has beaten it — would be
  /// unreadable.
  void recordTicTacToe(TicTacToeResult result) {
    final next = switch (result) {
      TicTacToeResult.win => state.copyWith(ticTacToeWins: state.ticTacToeWins + 1),
      TicTacToeResult.loss =>
        state.copyWith(ticTacToeLosses: state.ticTacToeLosses + 1),
      TicTacToeResult.draw =>
        state.copyWith(ticTacToeDraws: state.ticTacToeDraws + 1),
    };
    state = next;
    _persist(next);
  }

  /// Records one finished game of Ludo against the bots.
  ///
  /// CALLED ONCE, AT THE END, unlike [submit2048]. A 2048 score is meaningful at
  /// any moment so it is submitted every move; a Ludo game that was abandoned
  /// half-played is not a game, and counting it would quietly inflate "played"
  /// every time someone opened the board and left.
  void recordLudo({required bool won}) {
    final next = state.copyWith(
      ludoGamesPlayed: state.ludoGamesPlayed + 1,
      ludoWins: won ? state.ludoWins + 1 : state.ludoWins,
    );
    state = next;
    _persist(next);
  }

  /// Records one finished game of Chess against the AI.
  void recordChess(ChessResult result) {
    final next = switch (result) {
      ChessResult.win => state.copyWith(
          chessPlayed: state.chessPlayed + 1,
          chessWins: state.chessWins + 1,
        ),
      ChessResult.loss => state.copyWith(
          chessPlayed: state.chessPlayed + 1,
        ),
      ChessResult.draw => state.copyWith(
          chessPlayed: state.chessPlayed + 1,
          chessDraws: state.chessDraws + 1,
        ),
    };
    state = next;
    _persist(next);
  }

  /// Clears every record. Offered in the games hub, behind a confirm.
  void reset() {
    state = const GameScores();
    _persist(state);
  }

  Future<void> _persist(GameScores scores) async {
    final prefs = _prefs;
    if (prefs == null) {
      debugPrint('[GameScores] prefs unavailable — not persisted');
      return;
    }
    try {
      await prefs.setString(storageKey, jsonEncode(scores.toMap()));
    } catch (e) {
      debugPrint('[GameScores] persist failed: $e');
    }
  }
}

/// The human player's result in a game against the AI.
enum TicTacToeResult { win, loss, draw }

/// The human player's result in a chess game against the AI.
enum ChessResult { win, loss, draw }
