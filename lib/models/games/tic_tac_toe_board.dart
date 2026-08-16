/// Tic-Tac-Toe rules and a perfect opponent, as pure data.
///
/// NO FLUTTER IMPORTS, DELIBERATELY — same reasoning as `game_2048_board.dart`.
/// "The AI is unbeatable" is a claim about every reachable position, not about
/// the three games someone happened to play by hand, and it can only be asserted
/// by walking the game tree in a plain unit test.
library;

/// A mark on the board, or the absence of one.
enum Mark {
  empty,
  x,
  o;

  /// The mark whose turn follows this one. [empty] has no opponent and returns
  /// itself, which never happens in play but keeps the getter total.
  Mark get opponent => switch (this) {
        Mark.x => Mark.o,
        Mark.o => Mark.x,
        Mark.empty => Mark.empty,
      };

  String get label => switch (this) {
        Mark.x => 'X',
        Mark.o => 'O',
        Mark.empty => '',
      };
}

/// How a finished game finished.
enum GameOutcome { inProgress, xWins, oWins, draw }

/// An immutable 3x3 board.
///
/// Cells are a flat, row-major list of 9. Flat rather than nested so a cell is
/// addressed by one integer, which is what both the minimax loop and the grid
/// widget want.
class TicTacToeBoard {
  static const int size = 3;
  static const int cellCount = size * size;

  /// The eight winning lines, as flat index triples. Precomputed because
  /// [outcome] is called once per minimax node — tens of thousands of times for
  /// an opening move — and recomputing them there is the whole cost of the
  /// search.
  static const List<List<int>> winningLines = [
    [0, 1, 2], [3, 4, 5], [6, 7, 8], // rows
    [0, 3, 6], [1, 4, 7], [2, 5, 8], // columns
    [0, 4, 8], [2, 4, 6], // diagonals
  ];

  const TicTacToeBoard(this.cells);

  final List<Mark> cells;

  factory TicTacToeBoard.empty() =>
      TicTacToeBoard(List<Mark>.filled(cellCount, Mark.empty));

  Mark cellAt(int row, int col) => cells[row * size + col];

  List<int> get emptyIndices {
    final out = <int>[];
    for (var i = 0; i < cells.length; i++) {
      if (cells[i] == Mark.empty) out.add(i);
    }
    return out;
  }

  bool get isFull => !cells.contains(Mark.empty);

  /// Places [mark] at [index] and returns the new board.
  ///
  /// Returns `this` unchanged when the cell is taken or the index is out of
  /// range, so a double-tap during the AI's think cannot overwrite a played move.
  TicTacToeBoard place(int index, Mark mark) {
    if (index < 0 || index >= cellCount) return this;
    if (cells[index] != Mark.empty || mark == Mark.empty) return this;
    final next = List<Mark>.of(cells);
    next[index] = mark;
    return TicTacToeBoard(next);
  }

  /// The current result.
  GameOutcome get outcome {
    for (final line in winningLines) {
      final first = cells[line[0]];
      if (first == Mark.empty) continue;
      if (cells[line[1]] == first && cells[line[2]] == first) {
        return first == Mark.x ? GameOutcome.xWins : GameOutcome.oWins;
      }
    }
    return isFull ? GameOutcome.draw : GameOutcome.inProgress;
  }

  bool get isOver => outcome != GameOutcome.inProgress;

  /// The three cells of the winning line, or null when nobody has won. The grid
  /// widget uses this to strike through the line rather than guessing at it.
  List<int>? get winningLine {
    for (final line in winningLines) {
      final first = cells[line[0]];
      if (first == Mark.empty) continue;
      if (cells[line[1]] == first && cells[line[2]] == first) return line;
    }
    return null;
  }

  /// The mark whose turn it is, assuming X always opens.
  Mark get turn {
    var x = 0, o = 0;
    for (final cell in cells) {
      if (cell == Mark.x) x++;
      if (cell == Mark.o) o++;
    }
    return x == o ? Mark.x : Mark.o;
  }

  // ---------------------------------------------------------------------------
  // Minimax
  // ---------------------------------------------------------------------------

  /// The best move for [mark], or null when the game is already over.
  ///
  /// PERFECT PLAY, WHICH MEANS IT CANNOT BE BEATEN — only drawn. That is the v1
  /// requirement, and it is exhaustive rather than heuristic: 3x3 has at most
  /// 9! = 362,880 orderings and alpha-beta prunes that to something a phone
  /// evaluates in well under a frame, so there is no reason to approximate.
  ///
  /// DEPTH IS PART OF THE SCORE, and it is not cosmetic. Without it every win
  /// scores the same, so the AI is content to take a win in four moves when one
  /// is available immediately — which reads to a player as a bug, because the AI
  /// declines to finish. Preferring shallower wins and DEEPER losses also makes
  /// it play out a lost position properly instead of resigning into the fastest
  /// defeat.
  ///
  /// Ties break towards the lowest cell index. Deterministic on purpose: a test
  /// can then assert an exact move, and "unbeatable" is reproducible rather than
  /// sampled.
  int? bestMove(Mark mark) {
    if (isOver || mark == Mark.empty) return null;

    var bestScore = -1000;
    int? bestIndex;
    for (final index in emptyIndices) {
      final score = _minimax(
        place(index, mark),
        mark,
        mark.opponent,
        depth: 1,
        alpha: -1000,
        beta: 1000,
      );
      if (score > bestScore) {
        bestScore = score;
        bestIndex = index;
      }
    }
    return bestIndex;
  }

  /// Alpha-beta negamax-style search scored from [me]'s point of view.
  ///
  /// [turnOf] is the side to move in [board]. Scores are +10/-10 for a
  /// win/loss, adjusted by [depth] so sooner is better — see [bestMove].
  static int _minimax(
    TicTacToeBoard board,
    Mark me,
    Mark turnOf, {
    required int depth,
    required int alpha,
    required int beta,
  }) {
    final outcome = board.outcome;
    if (outcome != GameOutcome.inProgress) {
      return switch (outcome) {
        GameOutcome.draw => 0,
        GameOutcome.xWins => me == Mark.x ? 10 - depth : depth - 10,
        GameOutcome.oWins => me == Mark.o ? 10 - depth : depth - 10,
        GameOutcome.inProgress => 0,
      };
    }

    final maximising = turnOf == me;
    var best = maximising ? -1000 : 1000;
    var a = alpha;
    var b = beta;

    for (final index in board.emptyIndices) {
      final score = _minimax(
        board.place(index, turnOf),
        me,
        turnOf.opponent,
        depth: depth + 1,
        alpha: a,
        beta: b,
      );
      if (maximising) {
        if (score > best) best = score;
        if (best > a) a = best;
      } else {
        if (score < best) best = score;
        if (best < b) b = best;
      }
      // Pruning is safe here precisely because the score is exact rather than
      // heuristic: a cut-off branch cannot contain a better outcome.
      if (b <= a) break;
    }
    return best;
  }

  @override
  bool operator ==(Object other) {
    if (other is! TicTacToeBoard) return false;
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
        for (var c = 0; c < size; c++)
          cellAt(r, c) == Mark.empty ? '.' : cellAt(r, c).label,
      ].join(' '));
    }
    return rows.join('\n');
  }
}
