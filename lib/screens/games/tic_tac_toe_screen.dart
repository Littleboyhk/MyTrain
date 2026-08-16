import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/game_scores_store.dart';
import '../../l10n/app_localizations.dart';
import '../../models/games/tic_tac_toe_board.dart';
import '../../theme/games_theme.dart';
import '../../theme/motion.dart';
import '../../utils/haptics.dart';
import '../../widgets/games/arcade.dart';
import '../../widgets/games/tic_tac_toe_grid.dart';

/// Tic-Tac-Toe, against a perfect AI or a friend on the same device.
///
/// The human is always X and therefore always opens. That is not a detail: the AI
/// is unbeatable either way, but moving second against perfect play means the best
/// available result is a draw from the very first move, which reads as broken.
/// Opening keeps the game a genuine draw-or-lose rather than a foregone one.
class TicTacToeScreen extends ConsumerStatefulWidget {
  const TicTacToeScreen({super.key});

  @override
  ConsumerState<TicTacToeScreen> createState() => _TicTacToeScreenState();
}

class _TicTacToeScreenState extends ConsumerState<TicTacToeScreen> {
  TicTacToeBoard _board = TicTacToeBoard.empty();

  /// False = two players on one device.
  bool _vsAi = true;

  /// True while the AI's deliberate pause is running, so the grid ignores taps.
  bool _aiThinking = false;

  /// Set when this game's result has been recorded, so a rebuild cannot count the
  /// same finished game twice.
  bool _recorded = false;

  Timer? _aiTimer;

  static const Mark _human = Mark.x;
  static const Mark _ai = Mark.o;

  /// A visible pause before the AI answers.
  ///
  /// Minimax on 3x3 returns in well under a frame, so without this the AI's mark
  /// appears in the same frame as the player's and the board looks like it played
  /// itself. Uses a motion token rather than a literal.
  static const Duration _aiPause = Motion.medium;

  @override
  void dispose() {
    _aiTimer?.cancel();
    super.dispose();
  }

  void _reset() {
    _aiTimer?.cancel();
    Haptics.confirm();
    setState(() {
      _board = TicTacToeBoard.empty();
      _aiThinking = false;
      _recorded = false;
    });
  }

  void _setMode(bool vsAi) {
    if (vsAi == _vsAi) return;
    _aiTimer?.cancel();
    Haptics.selection();
    setState(() {
      _vsAi = vsAi;
      _board = TicTacToeBoard.empty();
      _aiThinking = false;
      _recorded = false;
    });
  }

  void _onCellTap(int index) {
    if (_aiThinking || _board.isOver) return;
    if (_board.cells[index] != Mark.empty) return;

    final mark = _vsAi ? _human : _board.turn;
    final next = _board.place(index, mark);
    if (next == _board) return;

    setState(() => _board = next);

    if (next.isOver) {
      _finish(next);
      return;
    }
    if (_vsAi) _scheduleAiMove();
  }

  void _scheduleAiMove() {
    setState(() => _aiThinking = true);
    _aiTimer?.cancel();
    _aiTimer = Timer(_aiPause, () {
      if (!mounted) return;
      final move = _board.bestMove(_ai);
      if (move == null) {
        setState(() => _aiThinking = false);
        return;
      }
      final next = _board.place(move, _ai);
      Haptics.tap();
      setState(() {
        _board = next;
        _aiThinking = false;
      });
      if (next.isOver) _finish(next);
    });
  }

  void _finish(TicTacToeBoard board) {
    if (_recorded) return;
    _recorded = true;
    Haptics.confirm();

    // Two-player results are deliberately not recorded — see
    // [GameScoresNotifier.recordTicTacToe].
    if (!_vsAi) return;

    final result = switch (board.outcome) {
      GameOutcome.draw => TicTacToeResult.draw,
      GameOutcome.xWins => TicTacToeResult.win, // the human is X
      GameOutcome.oWins => TicTacToeResult.loss,
      GameOutcome.inProgress => null,
    };
    if (result == null) return;
    ref.read(gameScoresProvider.notifier).recordTicTacToe(result);
  }

  /// The line above the board: whose turn, or how it ended.
  String _statusText(L10n t) {
    if (_board.isOver) {
      return switch (_board.outcome) {
        GameOutcome.draw => t.ticTacToeDraw,
        GameOutcome.xWins =>
          _vsAi ? t.ticTacToeYouWin : t.ticTacToeMarkWins(Mark.x.label),
        GameOutcome.oWins =>
          _vsAi ? t.ticTacToeYouLose : t.ticTacToeMarkWins(Mark.o.label),
        GameOutcome.inProgress => '',
      };
    }
    if (!_vsAi) return t.ticTacToePlayerTurn(_board.turn.label);
    return _aiThinking ? t.ticTacToeAiTurn : t.ticTacToeYourTurn;
  }

  @override
  Widget build(BuildContext context) {
    final t = L10n.of(context);
    final scores = ref.watch(gameScoresProvider);

    return Scaffold(
      backgroundColor: TicTacToePalette.background,
      body: Stack(
        children: [
          const Positioned.fill(
            child: ArcadeBackground(color: TicTacToePalette.background),
          ),
          SafeArea(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(18, 4, 18, 18),
              child: Column(
                children: [
                  _topBar(context, t),
                  const SizedBox(height: 14),
                  _modeToggle(t),
                  const SizedBox(height: 20),
                  Text(
                    _statusText(t),
                    style: GamesText.title
                        .copyWith(fontSize: 18, color: TicTacToePalette.text),
                  ),
                  const SizedBox(height: 18),
                  Expanded(
                    child: Center(
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 340),
                        child: AspectRatio(
                          aspectRatio: 1,
                          child: ArcadeCard(
                            // A white sheet with a visible edge, sitting on the
                            // off-white page: the board is a piece of paper.
                            color: TicTacToePalette.board,
                            borderColor: TicTacToePalette.boardEdge,
                            shadowColor: TicTacToePalette.boardEdge,
                            radius: 20,
                            padding: const EdgeInsets.all(14),
                            child: TicTacToeGrid(
                              board: _board,
                              enabled: !_aiThinking && !_board.isOver,
                              onTap: _onCellTap,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 18),
                  if (_board.isOver)
                    ArcadeButton(
                      label: t.gamesPlayAgain,
                      color: TicTacToePalette.toggleActive,
                      textColor: TicTacToePalette.toggleActiveText,
                      onTap: _reset,
                    )
                  else
                    _record(t, scores),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _topBar(BuildContext context, L10n t) {
    return Row(
      children: [
        IconButton(
          onPressed: () => Navigator.of(context).maybePop(),
          icon: const Icon(Icons.arrow_back_ios_new_rounded, size: 18),
          color: TicTacToePalette.text,
        ),
        Expanded(
          child: Text(
            t.ticTacToeName,
            style: GamesText.display.copyWith(color: TicTacToePalette.text),
          ),
        ),
        ArcadeButton(
          label: t.gamesNewGame,
          color: TicTacToePalette.toggleActive,
          textColor: TicTacToePalette.toggleActiveText,
          compact: true,
          onTap: _reset,
        ),
      ],
    );
  }

  /// vs AI / 2 Players, as a sliding pill. Same motion as the app's pills, its own
  /// colours: an ink block on a paper track.
  Widget _modeToggle(L10n t) {
    return ArcadeToggle(
      leftLabel: t.ticTacToeVsAi,
      rightLabel: t.ticTacToeTwoPlayer,
      rightSelected: !_vsAi,
      onChanged: (right) => _setMode(!right),
      trackColor: TicTacToePalette.toggleTrack,
      activeColor: TicTacToePalette.toggleActive,
      activeTextColor: TicTacToePalette.toggleActiveText,
      inactiveTextColor: TicTacToePalette.textMuted,
    );
  }

  Widget _record(L10n t, GameScores scores) {
    // Two-player mode has no record to show, and showing the AI record there
    // would imply those games count.
    if (!_vsAi) {
      return Text(
        t.ticTacToeAiNote,
        textAlign: TextAlign.center,
        style: GamesText.body
            .copyWith(color: TicTacToePalette.textMuted, fontSize: 12),
      );
    }
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        // Wins take O's blue and losses take X's red, because the human plays X:
        // a loss is the colour of the mark that beat you.
        _chip(t.ticTacToeRecordWins, scores.ticTacToeWins,
            TicTacToePalette.markO),
        const SizedBox(width: 8),
        _chip(t.ticTacToeRecordDraws, scores.ticTacToeDraws,
            TicTacToePalette.textMuted),
        const SizedBox(width: 8),
        _chip(t.ticTacToeRecordLosses, scores.ticTacToeLosses,
            TicTacToePalette.markX),
      ],
    );
  }

  Widget _chip(String label, int value, Color accent) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      decoration: BoxDecoration(
        color: TicTacToePalette.board,
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: accent.withValues(alpha: 0.55), width: 1.5),
      ),
      child: Text(
        '$label $value',
        style: GamesText.action.copyWith(fontSize: 12, color: accent),
      ),
    );
  }
}
