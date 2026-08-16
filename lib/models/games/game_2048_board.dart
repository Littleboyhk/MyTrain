/// The 2048 rules, as pure data.
///
/// NO FLUTTER IMPORTS, DELIBERATELY. Everything a passenger can do to this board
/// is a function from one immutable [Game2048Board] to the next, which is what
/// lets the merge rules be asserted directly in a unit test instead of pumped
/// through a widget tree. The screen owns animation and gestures; this file owns
/// what is true.
///
/// WHY IMMUTABLE. A slide is not an in-place mutation — it produces a new grid,
/// and the widget layer needs BOTH the old and the new one at once to animate a
/// tile from where it was to where it went. Mutating in place would destroy the
/// "where it was" half before it could be drawn.
library;

import 'dart:math';

/// Which way the passenger swiped.
enum SlideDirection { up, down, left, right }

/// One move's outcome: the resulting board, plus what the move earned.
///
/// [moved] is the load-bearing field. A swipe into a wall changes nothing, and a
/// board that spawns a new tile after a no-op move is the classic 2048 bug — it
/// hands out free tiles and makes the game unwinnable. Callers must check this
/// before spawning.
class Move2048 {
  const Move2048({
    required this.board,
    required this.gained,
    required this.moved,
    required this.mergedInto,
  });

  final Game2048Board board;

  /// Points earned by this move: the sum of every tile CREATED by a merge, which
  /// is the standard 2048 scoring rule.
  final int gained;

  /// Whether anything actually changed. False for a swipe into a wall.
  final bool moved;

  /// Flat indices of tiles that were just formed by a merge. The screen uses
  /// these to pop-scale exactly the tiles that combined, and to decide whether a
  /// merge haptic is warranted.
  final Set<int> mergedInto;
}

/// An immutable 4x4 grid of 2048 tiles.
///
/// Cells are stored as a flat, row-major [List] of length [size] * [size]. `0`
/// means empty; every other value is a power of two. Row-major and flat rather
/// than nested so a tile's identity through a move is a single integer index,
/// which is what the widget layer keys its animations on.
class Game2048Board {
  /// Grid edge length. The rules below are written against this rather than a
  /// hardcoded 4, so a 5x5 variant needs no new logic.
  static const int size = 4;

  /// The tile value that counts as winning. Reaching it does not END the game —
  /// 2048 traditionally lets you keep going, and stopping the board at 2048
  /// would delete the score a player is chasing.
  static const int winningTile = 2048;

  const Game2048Board(this.cells);

  /// Row-major, `size * size` entries. `0` is an empty cell.
  final List<int> cells;

  /// An empty board. Not a legal STARTING board — use [spawnInitial], because a
  /// real game opens with two tiles already placed.
  factory Game2048Board.empty() =>
      Game2048Board(List<int>.filled(size * size, 0));

  /// A fresh game: an empty grid with the two opening tiles placed.
  ///
  /// [random] is injected so a test can pin the layout. Callers in the app pass
  /// nothing and get a real [Random].
  factory Game2048Board.newGame({Random? random}) {
    final rng = random ?? Random();
    return Game2048Board.empty().spawnInitial(random: rng);
  }

  int cellAt(int row, int col) => cells[row * size + col];

  /// Flat indices of every empty cell, in row-major order.
  List<int> get emptyIndices {
    final out = <int>[];
    for (var i = 0; i < cells.length; i++) {
      if (cells[i] == 0) out.add(i);
    }
    return out;
  }

  /// The largest tile on the board, or 0 when empty.
  int get highestTile =>
      cells.fold(0, (best, value) => value > best ? value : best);

  /// Whether [winningTile] has been reached. Play may continue past it.
  bool get hasWon => highestTile >= winningTile;

  /// Places one new tile on a random empty cell and returns the new board.
  ///
  /// 90% chance of a 2, 10% of a 4 — the standard distribution. Returns `this`
  /// unchanged when the grid is full, so a caller cannot accidentally lose the
  /// board by spawning into no space.
  Game2048Board spawn({Random? random}) {
    final empties = emptyIndices;
    if (empties.isEmpty) return this;
    final rng = random ?? Random();
    final index = empties[rng.nextInt(empties.length)];
    final next = List<int>.of(cells);
    next[index] = rng.nextInt(10) == 0 ? 4 : 2;
    return Game2048Board(next);
  }

  /// Convenience for [Game2048Board.newGame]'s two opening tiles.
  Game2048Board spawnInitial({Random? random}) {
    final rng = random ?? Random();
    return spawn(random: rng).spawn(random: rng);
  }

  /// Applies a swipe, WITHOUT spawning a new tile.
  ///
  /// Spawning is the caller's next step and only when [Move2048.moved] is true —
  /// see that field for why the two are separated.
  Move2048 slide(SlideDirection direction) {
    final next = List<int>.filled(size * size, 0);
    final merged = <int>{};
    var gained = 0;
    var moved = false;

    for (var line = 0; line < size; line++) {
      // The indices of this row/column, ordered so that index 0 is the end the
      // tiles travel TOWARDS. Collapsing then always means "compact to the front
      // of this list", which is one rule instead of four.
      final indices = _lineIndices(direction, line);
      final values = [for (final i in indices) cells[i]];

      final collapsed = <int>[];
      final mergedFlags = <bool>[];
      for (final value in values) {
        if (value == 0) continue;
        // A tile may merge only once per move: 4-4-8 slides to 8-8, never 16.
        if (collapsed.isNotEmpty &&
            collapsed.last == value &&
            !mergedFlags.last) {
          collapsed[collapsed.length - 1] = value * 2;
          mergedFlags[mergedFlags.length - 1] = true;
          gained += value * 2;
        } else {
          collapsed.add(value);
          mergedFlags.add(false);
        }
      }

      for (var slot = 0; slot < size; slot++) {
        final target = indices[slot];
        final value = slot < collapsed.length ? collapsed[slot] : 0;
        next[target] = value;
        if (value != 0 && slot < mergedFlags.length && mergedFlags[slot]) {
          merged.add(target);
        }
        if (cells[target] != value) moved = true;
      }
    }

    return Move2048(
      board: Game2048Board(next),
      gained: gained,
      moved: moved,
      mergedInto: merged,
    );
  }

  /// The flat indices of one row or column, ordered towards [direction].
  ///
  /// `left` walks a row start-to-end; `right` walks it end-to-start; `up` and
  /// `down` do the same down a column. Every direction therefore reduces to
  /// "compact towards position 0 of this list".
  static List<int> _lineIndices(SlideDirection direction, int line) {
    return switch (direction) {
      SlideDirection.left => [for (var c = 0; c < size; c++) line * size + c],
      SlideDirection.right => [
          for (var c = size - 1; c >= 0; c--) line * size + c,
        ],
      SlideDirection.up => [for (var r = 0; r < size; r++) r * size + line],
      SlideDirection.down => [
          for (var r = size - 1; r >= 0; r--) r * size + line,
        ],
    };
  }

  /// Whether any of the four swipes would change the board.
  ///
  /// This — not "is the grid full" — is what ends a game. A full grid with two
  /// equal neighbours is still playable, and calling that a loss cuts games short
  /// at exactly the point they get interesting.
  bool get canMove =>
      SlideDirection.values.any((direction) => slide(direction).moved);

  bool get isGameOver => !canMove;

  /// Serialised form for the score store's "resume this game" payload.
  List<int> toJson() => List<int>.unmodifiable(cells);

  /// Rebuilds a board from [toJson], or null when the payload is not a usable
  /// grid. Returning null rather than a partial board keeps a corrupt preference
  /// from resuming into a half-empty game.
  static Game2048Board? tryFromJson(dynamic raw) {
    if (raw is! List || raw.length != size * size) return null;
    final out = <int>[];
    for (final value in raw) {
      final n = value is num ? value.toInt() : int.tryParse('$value');
      // Tiles are 0 or a power of two. Anything else means the payload was not
      // written by this code.
      if (n == null || n < 0 || (n != 0 && (n & (n - 1)) != 0)) return null;
      out.add(n);
    }
    return Game2048Board(out);
  }

  @override
  bool operator ==(Object other) {
    if (other is! Game2048Board) return false;
    for (var i = 0; i < cells.length; i++) {
      if (cells[i] != other.cells[i]) return false;
    }
    return true;
  }

  @override
  int get hashCode => Object.hashAll(cells);

  @override
  String toString() {
    final rows = <String>[];
    for (var r = 0; r < size; r++) {
      rows.add([
        for (var c = 0; c < size; c++) cellAt(r, c).toString().padLeft(4),
      ].join(' '));
    }
    return rows.join('\n');
  }
}
