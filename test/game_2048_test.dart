// The 2048 rules.
//
// WHY THESE ARE UNIT TESTS AND NOT WIDGET TESTS. Every rule below is a claim about
// a function from one board to the next, so asserting it through a widget pump
// would only add a source of failure that has nothing to do with the rule. The
// screen's job — gestures, animation, score readout — is the part that needs a
// tree; the merge rules are arithmetic.
//
// The classic 2048 bugs all have a test here by name: merging a tile twice in one
// move, spawning on a no-op swipe, and calling a full board a loss.
import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:my_train/models/games/game_2048_board.dart';

/// Builds a board from rows of ints, so a fixture reads like the grid it is.
Game2048Board board(List<List<int>> rows) {
  assert(rows.length == Game2048Board.size);
  return Game2048Board([for (final row in rows) ...row]);
}

const int _ = 0;

void main() {
  group('sliding and merging', () {
    test('a row compacts towards the swipe direction', () {
      final b = board([
        [_, 2, _, 4],
        [_, _, _, _],
        [_, _, _, _],
        [_, _, _, _],
      ]);
      expect(
        b.slide(SlideDirection.left).board,
        board([
          [2, 4, _, _],
          [_, _, _, _],
          [_, _, _, _],
          [_, _, _, _],
        ]),
      );
      expect(
        b.slide(SlideDirection.right).board,
        board([
          [_, _, 2, 4],
          [_, _, _, _],
          [_, _, _, _],
          [_, _, _, _],
        ]),
      );
    });

    test('equal neighbours merge and the score is the tile created', () {
      final move = board([
        [2, 2, _, _],
        [_, _, _, _],
        [_, _, _, _],
        [_, _, _, _],
      ]).slide(SlideDirection.left);

      expect(move.board.cells.first, 4);
      expect(move.gained, 4, reason: 'standard 2048 scoring: the NEW tile value');
      expect(move.moved, isTrue);
    });

    test('a tile formed by a merge cannot merge again in the same move', () {
      // THE CLASSIC BUG. 4-4-8 must become 8-8, never 16: the 8 produced by the
      // two 4s is not eligible to combine with the 8 behind it until next move.
      final move = board([
        [4, 4, 8, _],
        [_, _, _, _],
        [_, _, _, _],
        [_, _, _, _],
      ]).slide(SlideDirection.left);

      expect(
        move.board,
        board([
          [8, 8, _, _],
          [_, _, _, _],
          [_, _, _, _],
          [_, _, _, _],
        ]),
      );
      expect(move.gained, 8, reason: 'only the 4+4 merge scored');
    });

    test('a full row of pairs merges into two tiles, not one', () {
      final move = board([
        [2, 2, 2, 2],
        [_, _, _, _],
        [_, _, _, _],
        [_, _, _, _],
      ]).slide(SlideDirection.left);

      expect(
        move.board,
        board([
          [4, 4, _, _],
          [_, _, _, _],
          [_, _, _, _],
          [_, _, _, _],
        ]),
      );
      expect(move.gained, 8);
    });

    test('merging resolves from the direction of travel', () {
      // Swiping left, the LEADING pair merges: 2-2-2 -> 4-2, not 2-4.
      expect(
        board([
          [2, 2, 2, _],
          [_, _, _, _],
          [_, _, _, _],
          [_, _, _, _],
        ]).slide(SlideDirection.left).board,
        board([
          [4, 2, _, _],
          [_, _, _, _],
          [_, _, _, _],
          [_, _, _, _],
        ]),
      );
      // And swiping right, the rightmost pair does.
      expect(
        board([
          [_, 2, 2, 2],
          [_, _, _, _],
          [_, _, _, _],
          [_, _, _, _],
        ]).slide(SlideDirection.right).board,
        board([
          [_, _, 2, 4],
          [_, _, _, _],
          [_, _, _, _],
          [_, _, _, _],
        ]),
      );
    });

    test('vertical swipes work on columns, with the same rules', () {
      final move = board([
        [2, _, _, _],
        [2, _, _, _],
        [4, _, _, _],
        [_, _, _, _],
      ]).slide(SlideDirection.up);

      expect(move.board.cellAt(0, 0), 4);
      expect(move.board.cellAt(1, 0), 4);
      expect(move.board.cellAt(2, 0), 0);
      expect(move.gained, 4);
    });

    test('unequal neighbours do not merge', () {
      final move = board([
        [2, 4, _, _],
        [_, _, _, _],
        [_, _, _, _],
        [_, _, _, _],
      ]).slide(SlideDirection.left);
      expect(move.gained, 0);
      expect(move.mergedInto, isEmpty);
    });

    test('mergedInto reports where the new tiles landed', () {
      final move = board([
        [2, 2, _, _],
        [_, _, 8, 8],
        [_, _, _, _],
        [_, _, _, _],
      ]).slide(SlideDirection.left);
      // Row 0 merged into flat index 0, row 1 into flat index 4.
      expect(move.mergedInto, {0, 4});
    });
  });

  group('a move that changes nothing', () {
    test('is reported as not moved', () {
      // THE OTHER CLASSIC BUG. A swipe into a wall must be a no-op, because the
      // caller spawns a tile on every move that "happened" — and free tiles for
      // free swipes makes the game unloseable in one direction and unwinnable
      // overall.
      final b = board([
        [2, 4, _, _],
        [_, _, _, _],
        [_, _, _, _],
        [_, _, _, _],
      ]);
      final move = b.slide(SlideDirection.left);
      expect(move.moved, isFalse);
      expect(move.board, b);
    });

    test('an empty board reports no move in any direction', () {
      final empty = Game2048Board.empty();
      for (final d in SlideDirection.values) {
        expect(empty.slide(d).moved, isFalse, reason: '$d');
      }
    });

    test('a board of distinct tiles packed against a wall cannot move into it',
        () {
      final b = board([
        [2, 4, 8, 16],
        [4, 8, 16, 32],
        [8, 16, 32, 64],
        [16, 32, 64, 128],
      ]);
      expect(b.slide(SlideDirection.left).moved, isFalse);
      expect(b.slide(SlideDirection.up).moved, isFalse);
    });
  });

  group('game over', () {
    test('a full board with a mergeable pair is NOT over', () {
      // Ending the game on "grid is full" cuts it short exactly when it gets
      // interesting. The rule is "no move changes anything", not "no space".
      final b = board([
        [2, 4, 2, 4],
        [4, 2, 4, 2],
        [2, 4, 2, 4],
        [4, 2, 4, 4], // the pair
      ]);
      expect(b.emptyIndices, isEmpty, reason: 'the fixture must be full');
      expect(b.isGameOver, isFalse);
      expect(b.canMove, isTrue);
    });

    test('a full board with no equal neighbours is over', () {
      final b = board([
        [2, 4, 2, 4],
        [4, 2, 4, 2],
        [2, 4, 2, 4],
        [4, 2, 4, 2],
      ]);
      expect(b.emptyIndices, isEmpty);
      expect(b.isGameOver, isTrue);
      for (final d in SlideDirection.values) {
        expect(b.slide(d).moved, isFalse, reason: '$d');
      }
    });

    test('a board with an empty cell is never over', () {
      final b = board([
        [2, 4, 2, 4],
        [4, 2, 4, 2],
        [2, 4, 2, 4],
        [4, 2, 4, _],
      ]);
      expect(b.isGameOver, isFalse);
    });
  });

  group('spawning', () {
    test('a new game opens with exactly two tiles', () {
      // Seeded so the assertion is about the RULE, not about one lucky draw.
      for (var seed = 0; seed < 50; seed++) {
        final b = Game2048Board.newGame(random: Random(seed));
        final filled = b.cells.where((c) => c != 0).toList();
        expect(filled.length, 2, reason: 'seed $seed');
        expect(filled.every((v) => v == 2 || v == 4), isTrue,
            reason: 'seed $seed spawned $filled');
      }
    });

    test('spawn only ever fills an empty cell', () {
      var b = board([
        [2, 4, 8, 16],
        [32, 64, 128, 256],
        [512, 1024, 2, 4],
        [8, 16, 32, _],
      ]);
      b = b.spawn(random: Random(7));
      expect(b.cellAt(3, 3), isNot(0), reason: 'the only hole must be filled');
      expect(b.cellAt(0, 0), 2, reason: 'existing tiles are untouched');
    });

    test('spawning into a full board changes nothing', () {
      final full = board([
        [2, 4, 2, 4],
        [4, 2, 4, 2],
        [2, 4, 2, 4],
        [4, 2, 4, 2],
      ]);
      expect(full.spawn(random: Random(1)), full);
    });

    test('only 2s and 4s are ever spawned, and 4s are the minority', () {
      // The distribution is 90/10. Asserted loosely — this is a guard against a
      // wrong constant (e.g. spawning 8s, or 4s half the time), not a
      // statistical test.
      var fours = 0;
      const trials = 600;
      for (var i = 0; i < trials; i++) {
        final b = Game2048Board.empty().spawn(random: Random(i));
        final value = b.cells.firstWhere((c) => c != 0);
        expect(value == 2 || value == 4, isTrue);
        if (value == 4) fours++;
      }
      expect(fours, lessThan(trials ~/ 2));
    });
  });

  group('score-worthy state', () {
    test('highestTile finds the biggest tile', () {
      expect(
        board([
          [2, 4, 8, 16],
          [_, _, 512, _],
          [_, _, _, _],
          [_, _, _, _],
        ]).highestTile,
        512,
      );
      expect(Game2048Board.empty().highestTile, 0);
    });

    test('hasWon turns on at 2048 and stays on above it', () {
      expect(Game2048Board.empty().hasWon, isFalse);
      final at = board([
        [2048, _, _, _],
        [_, _, _, _],
        [_, _, _, _],
        [_, _, _, _],
      ]);
      expect(at.hasWon, isTrue);
      final above = board([
        [4096, _, _, _],
        [_, _, _, _],
        [_, _, _, _],
        [_, _, _, _],
      ]);
      expect(above.hasWon, isTrue,
          reason: 'reaching 2048 does not end the game, so above it still counts');
    });

    test('reaching 2048 leaves the board playable', () {
      final won = board([
        [2048, 2, _, _],
        [_, _, _, _],
        [_, _, _, _],
        [_, _, _, _],
      ]);
      expect(won.hasWon, isTrue);
      expect(won.isGameOver, isFalse);
    });
  });

  group('serialisation', () {
    test('round-trips a board', () {
      final b = Game2048Board.newGame(random: Random(3));
      expect(Game2048Board.tryFromJson(b.toJson()), b);
    });

    test('rejects a payload that is not a usable grid', () {
      expect(Game2048Board.tryFromJson(null), isNull);
      expect(Game2048Board.tryFromJson('nope'), isNull);
      expect(Game2048Board.tryFromJson([1, 2, 3]), isNull,
          reason: 'wrong length');
      expect(Game2048Board.tryFromJson(List<int>.filled(16, 3)), isNull,
          reason: '3 is not a power of two, so nothing here wrote it');
      expect(Game2048Board.tryFromJson(List<int>.filled(16, -2)), isNull);
    });

    test('accepts a grid of zeros and real powers of two', () {
      expect(Game2048Board.tryFromJson(List<int>.filled(16, 0)), isNotNull);
      expect(
        Game2048Board.tryFromJson(
            [2, 4, 8, 16, 32, 64, 128, 256, 512, 1024, 2048, 0, 0, 0, 0, 0]),
        isNotNull,
      );
    });
  });
}
