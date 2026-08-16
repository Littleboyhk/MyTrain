import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/game_scores_store.dart';
import '../../l10n/app_localizations.dart';
import '../../models/games/game_2048_board.dart';
import '../../theme/games_theme.dart';
import '../../theme/motion.dart';
import '../../utils/haptics.dart';
import '../../widgets/games/arcade.dart';
import '../../widgets/games/tile_2048.dart';

/// 2048.
///
/// The screen owns gestures, animation and the score readout; every rule lives in
/// [Game2048Board]. Nothing here reaches the network — see the note on
/// [GamesHubScreen].
class Game2048Screen extends ConsumerStatefulWidget {
  const Game2048Screen({super.key});

  @override
  ConsumerState<Game2048Screen> createState() => _Game2048ScreenState();
}

class _Game2048ScreenState extends ConsumerState<Game2048Screen> {
  late Game2048Board _board;
  int _score = 0;
  Set<int> _merged = const {};

  /// One level of undo, kept in memory only.
  ///
  /// Not persisted on purpose: an undo that survives a relaunch would let a
  /// player rewind a submitted high score, and the record is meant to be a record.
  Game2048Board? _previousBoard;
  int _previousScore = 0;

  /// True once 2048 has been reached AND the player has dismissed the banner, so
  /// it does not reappear on every subsequent merge.
  bool _winAcknowledged = false;

  /// Bumped on every move so the merge pop restarts even when the same cell
  /// merges twice in a row.
  int _moveCount = 0;

  final Random _random = Random();

  @override
  void initState() {
    super.initState();
    _board = Game2048Board.newGame(random: _random);
  }

  void _newGame() {
    Haptics.confirm();
    setState(() {
      _board = Game2048Board.newGame(random: _random);
      _score = 0;
      _merged = const {};
      _previousBoard = null;
      _previousScore = 0;
      _winAcknowledged = false;
      _moveCount++;
    });
  }

  void _undo() {
    final previous = _previousBoard;
    if (previous == null) return;
    Haptics.tap();
    setState(() {
      _board = previous;
      _score = _previousScore;
      _previousBoard = null;
      _merged = const {};
      _moveCount++;
    });
  }

  void _swipe(SlideDirection direction) {
    final move = _board.slide(direction);
    // A swipe into a wall must not spawn a tile — see [Move2048.moved].
    if (!move.moved) return;

    final before = _board;
    final beforeScore = _score;
    final spawned = move.board.spawn(random: _random);

    setState(() {
      _previousBoard = before;
      _previousScore = beforeScore;
      _board = spawned;
      _score += move.gained;
      _merged = move.mergedInto;
      _moveCount++;
    });

    if (move.mergedInto.isEmpty) {
      Haptics.selection();
    } else {
      Haptics.tap();
    }

    // Submitted every move rather than only at game over, so a record survives
    // the app being backgrounded mid-game. Monotonic, so this cannot lower it.
    ref.read(gameScoresProvider.notifier).submit2048(
          score: _score,
          highestTile: spawned.highestTile,
        );

    if (spawned.isGameOver) Haptics.confirm();
  }

  @override
  Widget build(BuildContext context) {
    final t = L10n.of(context);
    final scores = ref.watch(gameScoresProvider);
    final showWin = _board.hasWon && !_winAcknowledged;
    final showOver = _board.isGameOver;

    return Scaffold(
      backgroundColor: Game2048Palette.background,
      body: Stack(
        children: [
          const Positioned.fill(
            child: ArcadeBackground(color: Game2048Palette.background),
          ),
          SafeArea(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(18, 4, 18, 18),
              child: Column(
                children: [
                  _topBar(context, t),
                  const SizedBox(height: 14),
                  _scoreRow(context, t, scores),
                  const SizedBox(height: 18),
                  Expanded(
                    child: Center(
                      child: _boardArea(showWin, showOver, t),
                    ),
                  ),
                  const SizedBox(height: 14),
                  Text(
                    t.games2048Hint,
                    textAlign: TextAlign.center,
                    style: GamesText.body.copyWith(
                      color: Game2048Palette.text,
                      fontSize: 12,
                    ),
                  ),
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
          color: Game2048Palette.text,
        ),
        Expanded(
          child: Text(
            t.game2048Name,
            style: GamesText.display.copyWith(color: Game2048Palette.text),
          ),
        ),
        if (_previousBoard != null)
          Padding(
            padding: const EdgeInsets.only(right: 8),
            child: _smallButton(t.gamesUndo, _undo),
          ),
        _smallButton(t.gamesNewGame, _newGame),
      ],
    );
  }

  Widget _smallButton(String label, VoidCallback onTap) => ArcadeButton(
        label: label,
        color: Game2048Palette.brown,
        textColor: Game2048Palette.onBrown,
        compact: true,
        onTap: onTap,
      );

  Widget _scoreRow(BuildContext context, L10n t, GameScores scores) {
    return Row(
      children: [
        Expanded(child: _scoreCard(t.gamesScore, '$_score')),
        const SizedBox(width: 12),
        Expanded(child: _scoreCard(t.gamesBestScore, '${scores.best2048}')),
      ],
    );
  }

  /// The original's score boxes: a solid brown block with the label above the
  /// number, both in white.
  Widget _scoreCard(String label, String value) {
    return ArcadePanel(
      color: Game2048Palette.brown,
      radius: 12,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            label,
            style: GamesText.overline.copyWith(
              fontSize: 9.5,
              color: Game2048Palette.onBrown.withValues(alpha: 0.85),
            ),
          ),
          const SizedBox(height: 4),
          // 26 rather than the token's 28: two of these sit side by side and a
          // five-digit score has to fit on a 360dp screen.
          Text(
            value,
            maxLines: 1,
            style: GamesText.numeral
                .copyWith(fontSize: 26, color: Game2048Palette.onBrown),
          ),
        ],
      ),
    );
  }

  Widget _boardArea(bool showWin, bool showOver, L10n t) {
    return LayoutBuilder(
      builder: (context, constraints) {
        // Square, and never wider than the shorter axis allows.
        final side = min(constraints.maxWidth, constraints.maxHeight);
        const gap = 8.0;
        const padding = 10.0;
        final tile =
            (side - padding * 2 - gap * (Game2048Board.size - 1)) /
                Game2048Board.size;

        return SizedBox(
          width: side,
          height: side,
          child: Stack(
            children: [
              Positioned.fill(
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  // Velocity-based rather than pan-delta: a swipe on a 4x4 grid
                  // is a flick, and reading the drag end keeps a slow finger
                  // drag from firing four moves.
                  onHorizontalDragEnd: (d) {
                    final v = d.velocity.pixelsPerSecond.dx;
                    if (v.abs() < 80) return;
                    _swipe(v > 0 ? SlideDirection.right : SlideDirection.left);
                  },
                  onVerticalDragEnd: (d) {
                    final v = d.velocity.pixelsPerSecond.dy;
                    if (v.abs() < 80) return;
                    _swipe(v > 0 ? SlideDirection.down : SlideDirection.up);
                  },
                  child: ArcadePanel(
                    // The original's taupe grid — the board is a solid block with
                    // wells cut into it, not a translucent panel.
                    color: Game2048Palette.board,
                    radius: 14,
                    padding: const EdgeInsets.all(padding),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        for (var r = 0; r < Game2048Board.size; r++) ...[
                          Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              for (var c = 0; c < Game2048Board.size; c++) ...[
                                _cell(r, c, tile),
                                if (c < Game2048Board.size - 1)
                                  const SizedBox(width: gap),
                              ],
                            ],
                          ),
                          if (r < Game2048Board.size - 1)
                            const SizedBox(height: gap),
                        ],
                      ],
                    ),
                  ),
                ),
              ),
              if (showWin) _overlay(t.games2048Won, t.games2048KeepGoing, () {
                Haptics.tap();
                setState(() => _winAcknowledged = true);
              }),
              if (showOver && !showWin)
                _overlay(t.games2048GameOver, t.gamesTryAgain, _newGame),
            ],
          ),
        );
      },
    );
  }

  Widget _cell(int row, int col, double tile) {
    final index = row * Game2048Board.size + col;
    final value = _board.cells[index];
    final justMerged = _merged.contains(index);
    final child = Tile2048(value: value, size: tile);
    // Keyed on the move so a re-merge of the same cell restarts the pop.
    return justMerged
        ? MergePop(trigger: '$index-$_moveCount', child: child)
        : child;
  }

  /// The win / game-over scrim, drawn over the board rather than as a dialog so
  /// the final position stays visible behind it.
  Widget _overlay(String title, String action, VoidCallback onAction) {
    return Positioned.fill(
      child: TweenAnimationBuilder<double>(
        tween: Tween<double>(begin: 0, end: 1),
        duration: Motion.fast,
        curve: Curves.easeOutCubic,
        builder: (context, t, child) => Opacity(opacity: t, child: child),
        child: DecoratedBox(
          decoration: BoxDecoration(
            // The original's gold wash over the board, rather than a neutral
            // scrim — reaching 2048 should look like the tile you reached.
            color: Game2048Palette.winOverlay,
            borderRadius: BorderRadius.circular(14),
          ),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Text(
                title,
                textAlign: TextAlign.center,
                style: GamesText.display.copyWith(
                  fontSize: 22,
                  color: Game2048Palette.tileInk,
                ),
              ),
              const SizedBox(height: 16),
              ArcadeButton(
                label: action,
                color: Game2048Palette.brown,
                textColor: Game2048Palette.onBrown,
                onTap: onAction,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
