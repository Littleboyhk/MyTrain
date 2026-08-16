// Tic-Tac-Toe rules, and the claim that the AI cannot be beaten.
//
// "UNBEATABLE" IS A CLAIM ABOUT EVERY REACHABLE POSITION, so it is checked that
// way rather than by playing a few games. [_assertAiNeverLoses] walks the ENTIRE
// game tree from the AI's point of view: at every position where the human is to
// move it tries all of the human's legal moves, and at every position where the AI
// is to move it plays the one move `bestMove` actually returns. If any leaf of
// that search is a human win, the test fails and prints the losing line.
//
// That is exhaustive over the human's choices, which is the only side whose
// choices are free — the AI's are determined. 3x3 is small enough that this is a
// complete proof rather than a sample, and it runs in well under a second.
import 'package:flutter_test/flutter_test.dart';
import 'package:my_train/models/games/tic_tac_toe_board.dart';

/// Builds a board from three rows of `'x'`, `'o'` or `'.'`.
TicTacToeBoard board(List<String> rows) {
  final cells = <Mark>[];
  for (final row in rows) {
    for (final ch in row.replaceAll(' ', '').split('')) {
      cells.add(switch (ch) {
        'x' || 'X' => Mark.x,
        'o' || 'O' => Mark.o,
        _ => Mark.empty,
      });
    }
  }
  expect(cells.length, TicTacToeBoard.cellCount,
      reason: 'fixture must describe 9 cells');
  return TicTacToeBoard(cells);
}

void main() {
  group('outcome detection', () {
    test('finds every winning row', () {
      expect(board(['xxx', 'oo.', '...']).outcome, GameOutcome.xWins);
      expect(board(['oo.', 'xxx', '...']).outcome, GameOutcome.xWins);
      expect(board(['oo.', '...', 'xxx']).outcome, GameOutcome.xWins);
    });

    test('finds every winning column', () {
      expect(board(['x..', 'x.o', 'x.o']).outcome, GameOutcome.xWins);
      expect(board(['.x.', 'ox.', 'ox.']).outcome, GameOutcome.xWins);
      expect(board(['o.x', 'o.x', '..x']).outcome, GameOutcome.xWins);
    });

    test('finds both diagonals', () {
      expect(board(['x..', 'ox.', 'o.x']).outcome, GameOutcome.xWins);
      expect(board(['o.x', 'ox.', 'x..']).outcome, GameOutcome.xWins);
    });

    test('recognises an O win as well as an X win', () {
      expect(board(['ooo', 'xx.', '...']).outcome, GameOutcome.oWins);
    });

    test('a full board with no line is a draw', () {
      expect(board(['xxo', 'oox', 'xxo']).outcome, GameOutcome.draw);
    });

    test('an unfinished board is in progress', () {
      expect(board(['x..', '.o.', '...']).outcome, GameOutcome.inProgress);
      expect(TicTacToeBoard.empty().outcome, GameOutcome.inProgress);
    });

    test('the winning line is reported so the UI can strike it', () {
      expect(board(['xxx', 'oo.', '...']).winningLine, [0, 1, 2]);
      expect(board(['x..', 'ox.', 'o.x']).winningLine, [0, 4, 8]);
      expect(board(['x..', '.o.', '...']).winningLine, isNull);
    });
  });

  group('placing a mark', () {
    test('fills an empty cell', () {
      final b = TicTacToeBoard.empty().place(4, Mark.x);
      expect(b.cellAt(1, 1), Mark.x);
      expect(b.emptyIndices.length, 8);
    });

    test('refuses a taken cell, so a double tap cannot overwrite a move', () {
      final b = TicTacToeBoard.empty().place(0, Mark.x);
      expect(b.place(0, Mark.o), b, reason: 'unchanged board returned');
    });

    test('refuses an out-of-range index and an empty mark', () {
      final b = TicTacToeBoard.empty();
      expect(b.place(-1, Mark.x), b);
      expect(b.place(9, Mark.x), b);
      expect(b.place(0, Mark.empty), b);
    });

    test('does not mutate the board it came from', () {
      final before = TicTacToeBoard.empty();
      before.place(0, Mark.x);
      expect(before.cells.every((c) => c == Mark.empty), isTrue);
    });
  });

  group('turn order', () {
    test('X opens', () {
      expect(TicTacToeBoard.empty().turn, Mark.x);
    });

    test('alternates with each mark placed', () {
      var b = TicTacToeBoard.empty();
      expect(b.turn, Mark.x);
      b = b.place(0, Mark.x);
      expect(b.turn, Mark.o);
      b = b.place(1, Mark.o);
      expect(b.turn, Mark.x);
    });
  });

  group('the AI cannot be beaten', () {
    test('exhaustively, as O against every line the human can play', () {
      // The app's arrangement: human is X and opens, AI is O.
      _assertAiNeverLoses(
        board: TicTacToeBoard.empty(),
        ai: Mark.o,
        human: Mark.x,
        turnOf: Mark.x,
      );
    });

    test('exhaustively, as X opening against every human reply', () {
      // The reverse arrangement is not used by the screen, but a perfect player
      // must be perfect from either seat — and this catches an asymmetry in the
      // score sign that the O-side test could miss.
      _assertAiNeverLoses(
        board: TicTacToeBoard.empty(),
        ai: Mark.x,
        human: Mark.o,
        turnOf: Mark.x,
      );
    });

    test('it takes an immediate win rather than postponing it', () {
      // This is what the depth term in the score buys. Without it every win
      // scores the same and the AI is content to win later, which reads as the
      // AI refusing to finish the game.
      final b = board([
        'oo.',
        'xx.',
        '...',
      ]);
      expect(b.bestMove(Mark.o), 2, reason: 'complete the top row');
    });

    test('it blocks an immediate loss when it cannot win', () {
      final b = board([
        'xx.',
        'o..',
        '...',
      ]);
      expect(b.bestMove(Mark.o), 2, reason: 'X wins next move otherwise');
    });

    test('it prefers blocking a fork over an idle move', () {
      // X threatens two lines through the centre; O must take the only square
      // that answers both.
      final b = board([
        'x..',
        '.o.',
        '..x',
      ]);
      final move = b.bestMove(Mark.o);
      // Any of the four edges answers the double corner threat; a corner does
      // not. Asserting the SET keeps this from over-specifying the engine.
      expect([1, 3, 5, 7], contains(move));
    });

    test('returns null when the game is already decided', () {
      expect(board(['xxx', 'oo.', '...']).bestMove(Mark.o), isNull);
      expect(board(['xxo', 'oox', 'xxo']).bestMove(Mark.o), isNull);
    });

    test('never returns an occupied cell', () {
      var b = TicTacToeBoard.empty();
      var turn = Mark.x;
      while (!b.isOver) {
        final move = b.bestMove(turn)!;
        expect(b.cells[move], Mark.empty);
        b = b.place(move, turn);
        turn = turn.opponent;
      }
    });

    test('perfect against perfect is always a draw', () {
      var b = TicTacToeBoard.empty();
      var turn = Mark.x;
      while (!b.isOver) {
        b = b.place(b.bestMove(turn)!, turn);
        turn = turn.opponent;
      }
      expect(b.outcome, GameOutcome.draw);
    });
  });
}

/// Walks the whole game tree, failing if the human ever reaches a win.
///
/// The human branches on every legal move; the AI plays exactly what
/// [TicTacToeBoard.bestMove] returns. [line] accumulates the moves so a failure
/// names the sequence that beat it rather than just reporting that one exists.
void _assertAiNeverLoses({
  required TicTacToeBoard board,
  required Mark ai,
  required Mark human,
  required Mark turnOf,
  List<int> line = const [],
}) {
  final outcome = board.outcome;
  if (outcome != GameOutcome.inProgress) {
    final humanWon = (human == Mark.x && outcome == GameOutcome.xWins) ||
        (human == Mark.o && outcome == GameOutcome.oWins);
    expect(
      humanWon,
      isFalse,
      reason: 'the human beat the AI by playing $line:\n$board',
    );
    return;
  }

  if (turnOf == human) {
    // Every choice the free side can make.
    for (final move in board.emptyIndices) {
      _assertAiNeverLoses(
        board: board.place(move, human),
        ai: ai,
        human: human,
        turnOf: ai,
        line: [...line, move],
      );
    }
  } else {
    final move = board.bestMove(ai);
    expect(move, isNotNull, reason: 'AI had no move in an unfinished game');
    _assertAiNeverLoses(
      board: board.place(move!, ai),
      ai: ai,
      human: human,
      turnOf: human,
      line: [...line, move],
    );
  }
}
