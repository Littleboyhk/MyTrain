// The Ludo rules, one claim at a time.
//
// WHAT THIS FILE IS FOR. Ludo's rules are individually simple and collectively
// easy to get subtly wrong — a piece that can finish on an inexact roll, a capture
// on a safe square, a turn that quietly evaporates. None of those are visible as a
// crash; they are visible as a game that feels unfair, weeks later, with no way to
// tell whether the board or the bot did it. So every rule the feature claims is
// asserted here against a hand-built position rather than through play.
//
// POSITIONS ARE BUILT, NOT PLAYED INTO. `boardWith` drops pieces exactly where a
// rule needs them, which is the only way to test the last stretch of a game
// without simulating twenty minutes of dice.
//
// NOT COVERED, BECAUSE IT IS NOT IMPLEMENTED IN v1: blocking (two pieces of one
// colour barring a square). See the header of `ludo_board.dart`.
import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:my_train/models/games/ludo_board.dart';
import 'package:my_train/models/games/ludo_game.dart';

/// A piece id, by seat and index.
int piece(LudoSeat seat, int n) => seat.index * LudoBoard.piecesPerSeat + n;

/// A board with only the given pieces placed; everything else waits in its yard.
LudoBoard boardWith(Map<int, int> positions) {
  final progress =
      List<int>.filled(LudoBoard.pieceCount, LudoGeometry.yardProgress);
  positions.forEach((id, value) => progress[id] = value);
  return LudoBoard(progress);
}

/// A game with a board and a roll already in hand, so a rule can be examined
/// without rolling into it.
LudoGame gameWith(
  LudoBoard board, {
  LudoSeat turn = LudoSeat.red,
  int? dice,
  int sixStreak = 0,
  List<LudoSeat> seats = const [LudoSeat.red, LudoSeat.yellow],
}) =>
    LudoGame(
      board: board,
      seats: seats,
      turn: turn,
      dice: dice,
      sixStreak: sixStreak,
    );

/// Progress at which a piece of [seat] stands on shared ring square [ringIndex].
///
/// The seats' paths are offset by 13, so "both on the same square" is a different
/// number for each of them — computing it keeps the capture tests honest about
/// which board square is actually being shared.
int progressOnRing(LudoSeat seat, int ringIndex) =>
    (ringIndex - seat.ringEntry + LudoGeometry.ringLength) %
        LudoGeometry.ringLength;

void main() {
  group('leaving the yard', () {
    test('a roll other than six leaves every piece where it is', () {
      final board = LudoBoard.newGame();
      for (final dice in const [1, 2, 3, 4, 5]) {
        expect(board.legalMoves(LudoSeat.red, dice), isEmpty,
            reason: 'a $dice must not open the yard');
      }
    });

    test('a six opens the yard as ONE choice, not four', () {
      // The four waiting pieces are interchangeable. Offering four identical moves
      // would break the "exactly one legal move, play it" shortcut and make the
      // bot weigh the same decision four times.
      final moves = LudoBoard.newGame().legalMoves(LudoSeat.red, 6);
      expect(moves, hasLength(1));
      expect(moves.single.isYardExit, isTrue);
      expect(moves.single.from, LudoGeometry.yardProgress);
      expect(moves.single.to, 0);
      expect(moves.single.pieceId, piece(LudoSeat.red, 0),
          reason: 'the lowest piece id should be the representative');
    });

    test('a six offers the yard AND every piece already out', () {
      final board = boardWith({
        piece(LudoSeat.red, 0): 5,
        piece(LudoSeat.red, 1): 20,
      });
      final moves = board.legalMoves(LudoSeat.red, 6);
      expect(moves, hasLength(3));
      expect(moves.where((m) => m.isYardExit), hasLength(1));
      expect(moves.map((m) => m.to), containsAll(<int>[0, 11, 26]));
    });

    test('a piece landing on the entry square is on a safe one', () {
      // A piece that has just paid a six to come out cannot immediately be sent
      // back by the next opponent to roll — the entry square is protected.
      expect(LudoGeometry.isProtected(LudoSeat.red, 0), isTrue);
    });
  });

  group('finishing, which needs the exact roll', () {
    test('the exact roll goes home', () {
      final board = boardWith({piece(LudoSeat.red, 0): 53});
      final moves = board.legalMoves(LudoSeat.red, 3);
      expect(moves, hasLength(1));
      expect(moves.single.to, LudoGeometry.homeProgress);
      expect(moves.single.finishes, isTrue);
    });

    test('an overshoot is not a move at all', () {
      final board = boardWith({piece(LudoSeat.red, 0): 53});
      final runner = piece(LudoSeat.red, 0);
      for (final dice in const [4, 5, 6]) {
        final moves = board.legalMoves(LudoSeat.red, dice);
        expect(moves.where((m) => m.pieceId == runner), isEmpty,
            reason: 'a $dice from progress 53 overshoots home');
      }
      // With nothing else able to move, the turn has nothing at all to spend.
      final alone = boardWith({
        piece(LudoSeat.red, 0): 53,
        piece(LudoSeat.red, 1): LudoGeometry.homeProgress,
        piece(LudoSeat.red, 2): LudoGeometry.homeProgress,
        piece(LudoSeat.red, 3): LudoGeometry.homeProgress,
      });
      for (final dice in const [4, 5, 6]) {
        expect(alone.legalMoves(LudoSeat.red, dice), isEmpty);
      }
    });

    test('a piece already home never moves again', () {
      final board = boardWith({
        piece(LudoSeat.red, 0): LudoGeometry.homeProgress,
        piece(LudoSeat.red, 1): 10,
      });
      final moves = board.legalMoves(LudoSeat.red, 4);
      expect(moves, hasLength(1));
      expect(moves.single.pieceId, piece(LudoSeat.red, 1));
    });

    test('all four home is a win', () {
      final board = boardWith({
        for (var n = 0; n < 4; n++)
          piece(LudoSeat.red, n): LudoGeometry.homeProgress,
      });
      expect(board.homeCount(LudoSeat.red), 4);
      expect(board.hasWon(LudoSeat.red), isTrue);
      expect(board.hasWon(LudoSeat.yellow), isFalse);
    });

    test('a seat that never played has not won by default', () {
      // Every unused seat sits at progress -1, and a game with one bot leaves two
      // seats unused. Counting those as finished would end the game instantly.
      expect(LudoBoard.newGame().hasWon(LudoSeat.blue), isFalse);
    });
  });

  group('capturing', () {
    test('landing on an opponent sends it home', () {
      const target = 5; // a plain ring square
      final board = boardWith({
        piece(LudoSeat.red, 0): 2,
        piece(LudoSeat.yellow, 0): progressOnRing(LudoSeat.yellow, target),
      });
      final move = board.legalMoves(LudoSeat.red, 3).single;

      expect(move.to, target);
      expect(move.captured, [piece(LudoSeat.yellow, 0)]);

      final after = board.apply(move);
      expect(after.progressOf(piece(LudoSeat.yellow, 0)),
          LudoGeometry.yardProgress);
      expect(after.progressOf(piece(LudoSeat.red, 0)), target);
    });

    test('two opponents on one square both go home', () {
      const target = 5;
      final board = boardWith({
        piece(LudoSeat.red, 0): 2,
        piece(LudoSeat.yellow, 0): progressOnRing(LudoSeat.yellow, target),
        piece(LudoSeat.green, 0): progressOnRing(LudoSeat.green, target),
      });
      final move = board.legalMoves(LudoSeat.red, 3).single;
      expect(move.captured,
          [piece(LudoSeat.green, 0), piece(LudoSeat.yellow, 0)]);
      final after = board.apply(move);
      expect(after.ringCount(LudoSeat.green), 0);
      expect(after.ringCount(LudoSeat.yellow), 0);
    });

    test('a safe square shelters whoever is standing on it', () {
      // THE RULE THAT MAKES SAFE SQUARES WORTH ANYTHING. Ring index 8 is red's
      // star; an opponent may land there, and both pieces then share it.
      const target = 8;
      final board = boardWith({
        piece(LudoSeat.red, 0): 5,
        piece(LudoSeat.yellow, 0): progressOnRing(LudoSeat.yellow, target),
      });
      final move = board.legalMoves(LudoSeat.red, 3).single;

      expect(move.to, target);
      expect(move.captures, isFalse);
      final after = board.apply(move);
      expect(after.progressOf(piece(LudoSeat.yellow, 0)),
          progressOnRing(LudoSeat.yellow, target),
          reason: 'the sheltered piece must not be moved');
      expect(after.piecesOnRingIndex(target), hasLength(2));
    });

    test('an entry square is safe for the same reason', () {
      const target = 13; // green's entry
      final board = boardWith({
        piece(LudoSeat.red, 0): 10,
        piece(LudoSeat.green, 0): 0, // standing on its own entry
      });
      final move = board.legalMoves(LudoSeat.red, 3).single;
      expect(move.to, target);
      expect(move.captures, isFalse);
    });

    test('a piece never captures its own colour', () {
      final board = boardWith({
        piece(LudoSeat.red, 0): 2,
        piece(LudoSeat.red, 1): 5,
      });
      final move = board.legalMoves(LudoSeat.red, 3)
          .firstWhere((m) => m.pieceId == piece(LudoSeat.red, 0));
      expect(move.captures, isFalse);
      final after = board.apply(move);
      expect(after.progressOf(piece(LudoSeat.red, 1)), 5);
      expect(after.piecesOnRingIndex(5), hasLength(2),
          reason: 'two of a seat\'s own pieces may share a square in v1');
    });

    test('nothing can be captured inside a home column', () {
      // Two seats' columns are private, and progress 51+ is off the shared ring —
      // so a move that lands there can never carry a capture.
      final board = boardWith({
        piece(LudoSeat.red, 0): 50,
        piece(LudoSeat.yellow, 0): 51,
      });
      final move = board.legalMoves(LudoSeat.red, 2).single;
      expect(move.to, 52);
      expect(move.captures, isFalse);
      expect(move.entersHomeColumn, isTrue);
    });
  });

  group('extra turns', () {
    test('a six rolls again', () {
      final game = gameWith(LudoBoard.newGame(), dice: 6);
      final after = game.play(game.legalMoves.single);
      expect(after.turn, LudoSeat.red);
      expect(after.dice, isNull, reason: 'the extra turn starts with a new roll');
    });

    test('a capture rolls again, even on a small roll', () {
      const target = 5;
      final board = boardWith({
        piece(LudoSeat.red, 0): 2,
        piece(LudoSeat.yellow, 0): progressOnRing(LudoSeat.yellow, target),
      });
      final game = gameWith(board, dice: 3);
      final after = game.play(game.legalMoves.single);
      expect(after.turn, LudoSeat.red);
    });

    test('getting a piece home rolls again', () {
      final board = boardWith({piece(LudoSeat.red, 0): 53});
      final game = gameWith(board, dice: 3);
      final after = game.play(game.legalMoves.single);
      expect(after.turn, LudoSeat.red);
    });

    test('an ordinary move hands the turn on', () {
      final board = boardWith({piece(LudoSeat.red, 0): 10});
      final game = gameWith(board, dice: 3);
      final after = game.play(game.legalMoves.single);
      expect(after.turn, LudoSeat.yellow);
      expect(after.sixStreak, 0);
    });
  });

  group('three sixes forfeits the turn', () {
    test('the third six is unusable and the turn passes', () {
      var game = gameWith(LudoBoard.newGame());

      game = game.rolled(6);
      expect(game.sixStreak, 1);
      game = game.play(game.legalMoves.single); // yard exit, extra turn

      game = game.rolled(6);
      expect(game.sixStreak, 2);
      game = game.play(game.legalMoves.first);

      game = game.rolled(6);
      expect(game.sixStreak, 3);
      expect(game.legalMoves, isEmpty,
          reason: 'the third six may not be spent');
      expect(game.mustPass, isTrue);
      expect(game.passReason, LudoPassReason.threeSixes);

      final passed = game.passTurn();
      expect(passed.turn, LudoSeat.yellow);
      expect(passed.sixStreak, 0);
      expect(passed.dice, isNull);
    });

    test('a non-six resets the count', () {
      var game = gameWith(LudoBoard.newGame());
      game = game.rolled(6);
      game = game.play(game.legalMoves.single);
      expect(game.sixStreak, 1);

      game = game.rolled(3);
      expect(game.sixStreak, 0);
    });

    test('the streak does not carry across seats', () {
      // Two seats each rolling a six is not a streak, and treating it as one
      // would forfeit an innocent turn.
      var game = gameWith(boardWith({piece(LudoSeat.red, 0): 10}), dice: 3);
      game = game.play(game.legalMoves.single); // turn -> yellow
      expect(game.turn, LudoSeat.yellow);
      expect(game.sixStreak, 0);
    });
  });

  group('a turn with nothing to do', () {
    test('all pieces in the yard and no six: the turn passes', () {
      final game = gameWith(LudoBoard.newGame(), dice: 4);
      expect(game.legalMoves, isEmpty);
      expect(game.mustPass, isTrue);
      expect(game.passReason, LudoPassReason.noLegalMove);
      expect(game.passTurn().turn, LudoSeat.yellow);
    });

    test('every piece would overshoot home: the turn passes', () {
      final board = boardWith({
        piece(LudoSeat.red, 0): 54,
        piece(LudoSeat.red, 1): LudoGeometry.homeProgress,
        piece(LudoSeat.red, 2): LudoGeometry.homeProgress,
        piece(LudoSeat.red, 3): LudoGeometry.homeProgress,
      });
      final game = gameWith(board, dice: 5);
      expect(game.mustPass, isTrue);
      expect(game.passReason, LudoPassReason.noLegalMove);
    });

    test('a pass is not a move: the board is untouched', () {
      final board = boardWith({piece(LudoSeat.red, 0): 54});
      final game = gameWith(board, dice: 5);
      expect(game.passTurn().board, board);
    });
  });

  group('the game refuses what it cannot honour', () {
    test('a second roll before moving is ignored', () {
      final game = gameWith(LudoBoard.newGame()).rolled(6);
      expect(game.rolled(3).dice, 6, reason: 'a double tap must not re-roll');
    });

    test('an impossible dice value is ignored', () {
      final game = gameWith(LudoBoard.newGame());
      expect(game.rolled(0), same(game));
      expect(game.rolled(7), same(game));
    });

    test('a stale move is refused rather than applied', () {
      // The shape of a tap that arrives after the piece has already moved — a real
      // possibility with a queued hop animation.
      final board = boardWith({piece(LudoSeat.red, 0): 10});
      final game = gameWith(board, dice: 3);
      const stale = LudoMove(pieceId: 0, from: 40, to: 43);
      expect(game.play(stale), same(game));
      expect(board.apply(stale), same(board));
    });

    test('a move played after the game is won changes nothing', () {
      final board = boardWith({
        for (var n = 0; n < 4; n++)
          piece(LudoSeat.red, n): LudoGeometry.homeProgress,
        piece(LudoSeat.yellow, 0): 10,
      });
      final game = LudoGame(
        board: board,
        seats: const [LudoSeat.red, LudoSeat.yellow],
        turn: LudoSeat.yellow,
        dice: 3,
        winner: LudoSeat.red,
      );
      expect(game.isOver, isTrue);
      expect(game.legalMoves, isEmpty);
      expect(game.play(const LudoMove(pieceId: 8, from: 10, to: 13)), same(game));
    });

    test('winning is recorded the moment the fourth piece lands', () {
      final board = boardWith({
        piece(LudoSeat.red, 0): LudoGeometry.homeProgress,
        piece(LudoSeat.red, 1): LudoGeometry.homeProgress,
        piece(LudoSeat.red, 2): LudoGeometry.homeProgress,
        piece(LudoSeat.red, 3): 53,
      });
      final game = gameWith(board, dice: 3);
      final after = game.play(game.legalMoves.single);
      expect(after.winner, LudoSeat.red);
      expect(after.isOver, isTrue);
    });
  });

  group('who is at the table', () {
    test('one bot sits diagonally opposite, so the paths actually overlap', () {
      final game = LudoGame.vsBots(botCount: 1);
      expect(game.seats, [LudoSeat.red, LudoSeat.yellow]);
      expect(game.turn, LudoSeat.red, reason: 'the human always opens');
      expect(game.isHumanTurn, isTrue);
    });

    test('two and three bots fill the board clockwise', () {
      expect(LudoGame.vsBots(botCount: 2).seats,
          [LudoSeat.red, LudoSeat.green, LudoSeat.yellow]);
      expect(LudoGame.vsBots(botCount: 3).seats, LudoSeat.values);
    });

    test('an out-of-range bot count is clamped, not thrown', () {
      expect(LudoGame.vsBots(botCount: 0).seats, hasLength(2));
      expect(LudoGame.vsBots(botCount: 9).seats, hasLength(4));
    });

    test('the turn skips seats that are not playing', () {
      final game = LudoGame.vsBots(botCount: 1);
      expect(game.nextSeat, LudoSeat.yellow);
      expect(game.copyWith(turn: LudoSeat.yellow).nextSeat, LudoSeat.red);
    });

    test('an unused seat never gets a legal move', () {
      final game = LudoGame.vsBots(botCount: 1);
      expect(game.board.legalMoves(LudoSeat.blue, 6), hasLength(1),
          reason: 'the board itself is seat-agnostic');
      // ...but the game never gives blue a turn, which is what matters.
      final turns = <LudoSeat>{};
      var walk = game;
      for (var i = 0; i < 8; i++) {
        turns.add(walk.turn);
        walk = walk.copyWith(turn: walk.nextSeat);
      }
      expect(turns, {LudoSeat.red, LudoSeat.yellow});
    });
  });

  group('serialisation', () {
    test('a board round-trips', () {
      final board = boardWith({
        piece(LudoSeat.red, 0): 0,
        piece(LudoSeat.red, 1): 56,
        piece(LudoSeat.yellow, 3): 33,
      });
      expect(LudoBoard.tryFromJson(board.toJson()), board);
    });

    test('a corrupt payload is refused whole', () {
      expect(LudoBoard.tryFromJson(null), isNull);
      expect(LudoBoard.tryFromJson('16525'), isNull);
      expect(LudoBoard.tryFromJson(List<int>.filled(15, -1)), isNull);
      expect(LudoBoard.tryFromJson(List<int>.filled(16, 57)), isNull,
          reason: 'past home is not a position');
      expect(LudoBoard.tryFromJson(List<int>.filled(16, -2)), isNull);
    });
  });

  group('rolling a real die', () {
    test('only ever produces 1 to 6', () {
      final random = Random(7);
      var game = gameWith(LudoBoard.newGame());
      for (var i = 0; i < 200; i++) {
        final rolled = game.rollWith(random);
        expect(rolled.dice, inInclusiveRange(1, 6));
        game = rolled.passTurn();
      }
    });

    test('a seeded sequence is reproducible, so a test can pin a game', () {
      List<int> sequence() {
        final random = Random(42);
        var game = gameWith(LudoBoard.newGame());
        final rolls = <int>[];
        for (var i = 0; i < 10; i++) {
          game = game.rollWith(random);
          rolls.add(game.dice!);
          game = game.passTurn();
        }
        return rolls;
      }

      expect(sequence(), sequence());
    });
  });
}
