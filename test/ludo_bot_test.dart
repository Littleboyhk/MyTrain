// What the Ludo bot may be relied on to do — and, just as importantly, what it may
// be relied on never to do.
//
// THE CLAIMS THIS FILE EXISTS TO PROVE.
//
//  1. It takes a capture when one is there. That is the single biggest swing in
//     Ludo, and a bot that walks past one does not read as an opponent.
//  2. It prefers safety when the alternative costs nothing.
//  3. It NEVER returns a move the rules do not allow. This one is checked by fuzz
//     rather than by example: an illegal move would be applied by the screen and
//     corrupt the board, and the positions where it might happen (a piece on 54, a
//     crowded safe square) are exactly the ones nobody thinks to write by hand.
//  4. A whole game finishes. A bot that can reach a position where it declines to
//     move would hang the screen forever, and no amount of single-move testing
//     would reveal it — so complete games are played out, seeded, and the winner
//     checked.
//
// The deliberate imperfection is tested too: with the blunder dice removed the bot
// is predictable, and with them at 1.0 it is not. That is the property that keeps
// it beatable.
import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:my_train/models/games/ludo_board.dart';
import 'package:my_train/models/games/ludo_bot.dart';
import 'package:my_train/models/games/ludo_game.dart';

int piece(LudoSeat seat, int n) => seat.index * LudoBoard.piecesPerSeat + n;

LudoBoard boardWith(Map<int, int> positions) {
  final progress =
      List<int>.filled(LudoBoard.pieceCount, LudoGeometry.yardProgress);
  positions.forEach((id, value) => progress[id] = value);
  return LudoBoard(progress);
}

LudoGame gameWith(
  LudoBoard board, {
  LudoSeat turn = LudoSeat.red,
  int? dice,
  List<LudoSeat> seats = const [LudoSeat.red, LudoSeat.yellow],
}) =>
    LudoGame(board: board, seats: seats, turn: turn, dice: dice);

/// Progress at which a piece of [seat] stands on shared ring square [ringIndex].
int progressOnRing(LudoSeat seat, int ringIndex) =>
    (ringIndex - seat.ringEntry + LudoGeometry.ringLength) %
        LudoGeometry.ringLength;

/// A bot with its judgement exposed: no blunders, no second-best.
const LudoBot decisive = LudoBot(blunderChance: 0, secondBestChance: 0);

/// Plays [game] to its end and returns it, asserting the machine never stalls.
LudoGame playOut(
  LudoGame start,
  LudoBot bot,
  Random random, {
  int cap = 6000,
}) {
  var game = start;
  var turns = 0;
  while (!game.isOver) {
    expect(turns++, lessThan(cap),
        reason: 'a game of Ludo did not finish in $cap turns:\n$game');

    game = game.rollWith(random);
    expect(game.dice, isNotNull, reason: 'the roll did not take: $game');

    if (game.mustPass) {
      game = game.passTurn();
      continue;
    }

    final move = bot.choose(game, random: random);
    expect(move, isNotNull,
        reason: 'the bot declined a position it had moves in:\n$game');
    final before = game.board;
    game = game.play(move!);
    expect(game.board, isNot(before),
        reason: 'the move was refused, which would loop forever:\n$move');
  }
  return game;
}

/// Every progress value is a real position, and nobody has more pieces than they
/// started with. Cheap enough to assert after every game.
void expectSaneBoard(LudoBoard board) {
  for (var id = 0; id < LudoBoard.pieceCount; id++) {
    expect(board.progressOf(id),
        inInclusiveRange(LudoGeometry.yardProgress, LudoGeometry.homeProgress));
  }
  for (final seat in LudoSeat.values) {
    expect(board.homeCount(seat), lessThanOrEqualTo(LudoBoard.piecesPerSeat));
  }
}

void main() {
  group('it takes the capture', () {
    test('over an ordinary advance', () {
      const target = 5;
      final board = boardWith({
        piece(LudoSeat.red, 0): 2, // can take on 3
        piece(LudoSeat.red, 1): 30, // or just advance
        piece(LudoSeat.yellow, 0): progressOnRing(LudoSeat.yellow, target),
      });
      final chosen = decisive.choose(gameWith(board, dice: 3), random: Random(1));

      expect(chosen, isNotNull);
      expect(chosen!.captures, isTrue);
      expect(chosen.captured, [piece(LudoSeat.yellow, 0)]);
    });

    test('over getting its own piece home', () {
      // Deliberate ranking: a capture undoes an opponent's whole lap AND earns
      // another roll, so it outranks even finishing. See LudoBot.kCaptureBase.
      const target = 5;
      final board = boardWith({
        piece(LudoSeat.red, 0): 2, // takes on 3
        piece(LudoSeat.red, 1): 53, // finishes on 3
        piece(LudoSeat.yellow, 0): progressOnRing(LudoSeat.yellow, target),
      });
      final chosen = decisive.choose(gameWith(board, dice: 3), random: Random(2));
      expect(chosen!.captures, isTrue);
    });

    test('and prefers the capture that hurts most', () {
      // Two captures available on the same roll: one victim two squares out, one
      // nearly home.
      final board = boardWith({
        piece(LudoSeat.red, 0): 2,
        piece(LudoSeat.red, 1): 20,
        piece(LudoSeat.yellow, 0): progressOnRing(LudoSeat.yellow, 5),
        piece(LudoSeat.yellow, 1): progressOnRing(LudoSeat.yellow, 23),
      });
      // Yellow's piece on ring 23 has travelled much further than the one on 5.
      final far = progressOnRing(LudoSeat.yellow, 23);
      final near = progressOnRing(LudoSeat.yellow, 5);
      expect(far, greaterThan(near));

      final chosen = decisive.choose(gameWith(board, dice: 3), random: Random(3));
      expect(chosen!.captured, [piece(LudoSeat.yellow, 1)],
          reason: 'the more valuable victim should be the one taken');
    });

    test('every single-capture position in a fuzz sweep is taken', () {
      // The claim as a property rather than as three examples.
      final random = Random(20260815);
      var checked = 0;
      for (var i = 0; i < 4000 && checked < 300; i++) {
        final progress = <int>[
          for (var id = 0; id < LudoBoard.pieceCount; id++)
            random.nextInt(LudoGeometry.homeProgress + 2) - 1,
        ];
        final board = LudoBoard(progress);
        final dice = random.nextInt(6) + 1;
        final moves = board.legalMoves(LudoSeat.red, dice);
        if (moves.length < 2) continue;
        if (moves.where((m) => m.captures).length != 1) continue;

        checked++;
        final chosen =
            decisive.choose(gameWith(board, dice: dice), random: Random(i));
        expect(chosen!.captures, isTrue,
            reason: 'declined a capture in:\n$board (dice $dice)');
      }
      expect(checked, greaterThan(50),
          reason: 'the sweep did not find enough capture positions to be '
              'meaningful — it proved nothing');
    });
  });

  group('it prefers not to be taken', () {
    test('a safe landing beats an exposed one of the same length', () {
      // Both moves advance three. One lands on red's star (ring 8), the other on a
      // plain square with an opponent four behind it.
      final board = boardWith({
        piece(LudoSeat.red, 0): 5, // -> 8, safe
        piece(LudoSeat.red, 1): 19, // -> 22, exposed
        piece(LudoSeat.yellow, 0): progressOnRing(LudoSeat.yellow, 18),
      });
      final chosen = decisive.choose(gameWith(board, dice: 3), random: Random(4));
      expect(chosen!.pieceId, piece(LudoSeat.red, 0));
      expect(LudoGeometry.isProtected(LudoSeat.red, chosen.to), isTrue);
    });

    test('a threatened piece is worth moving out of the way', () {
      // An opponent sits three behind red's piece on 30. A roll of 4 carries that
      // piece to ring 34, which is a star — so moving it genuinely escapes, rather
      // than shuffling it along inside the same firing line.
      final board = boardWith({
        piece(LudoSeat.red, 0): 30,
        piece(LudoSeat.red, 1): 40,
        piece(LudoSeat.yellow, 0): progressOnRing(LudoSeat.yellow, 27),
      });
      expect(decisive.threatTo(board, LudoSeat.red, 30), greaterThan(0));
      expect(decisive.threatTo(board, LudoSeat.red, 40), 0,
          reason: 'the second piece is out of reach and needs no rescue');

      final chosen = decisive.choose(gameWith(board, dice: 4), random: Random(5));
      expect(chosen!.pieceId, piece(LudoSeat.red, 0));
      expect(LudoGeometry.isProtected(LudoSeat.red, chosen.to), isTrue);
    });

    test('shuffling along inside the same firing line is not an escape', () {
      // The counterpart, and the reason the escape bonus alone cannot decide a
      // move: 30 -> 32 is still within one roll of the same opponent, so the bot
      // spends the turn on the piece that is actually getting somewhere.
      final board = boardWith({
        piece(LudoSeat.red, 0): 30,
        piece(LudoSeat.red, 1): 40,
        piece(LudoSeat.yellow, 0): progressOnRing(LudoSeat.yellow, 27),
      });
      expect(decisive.threatTo(board, LudoSeat.red, 32), greaterThan(0));

      final chosen = decisive.choose(gameWith(board, dice: 2), random: Random(5));
      expect(chosen!.pieceId, piece(LudoSeat.red, 1));
    });

    test('nothing in the yard, on a star, in a column or home is ever at risk',
        () {
      final board = boardWith({
        piece(LudoSeat.red, 0): 8, // star
        piece(LudoSeat.red, 1): 52, // home column
        piece(LudoSeat.red, 2): LudoGeometry.homeProgress,
        for (var n = 0; n < 4; n++)
          piece(LudoSeat.yellow, n): progressOnRing(LudoSeat.yellow, 5),
      });
      expect(decisive.threatTo(board, LudoSeat.red, 8), 0);
      expect(decisive.threatTo(board, LudoSeat.red, 52), 0);
      expect(decisive.threatTo(board, LudoSeat.red, LudoGeometry.homeProgress), 0);
      expect(decisive.threatTo(board, LudoSeat.red, LudoGeometry.yardProgress), 0);
    });

    test('an opponent that would turn off the ring is not a threat', () {
      // A piece two squares from its own turn-off cannot reach a square four
      // ahead — it leaves the shared ring first. Counting it would make the bot
      // flinch from nothing.
      final board = boardWith({
        piece(LudoSeat.red, 0): 5,
        piece(LudoSeat.yellow, 0): LudoGeometry.ringSteps - 2,
      });
      final yellowAt = LudoGeometry.ringIndexOf(
          LudoSeat.yellow, LudoGeometry.ringSteps - 2);
      final redAt = LudoGeometry.ringIndexOf(LudoSeat.red, 5);
      final gap = (redAt - yellowAt + LudoGeometry.ringLength) %
          LudoGeometry.ringLength;
      // Only meaningful if the geometry actually puts them within a roll.
      if (gap >= 1 && gap <= 6) {
        expect(decisive.threatTo(board, LudoSeat.red, 5), 0);
      }
    });

    test('a 6 gets a second piece out when only one is on the board', () {
      // Mobility over progress: one piece out means one thing to do per turn.
      final board = boardWith({piece(LudoSeat.red, 0): 20});
      final chosen = decisive.choose(gameWith(board, dice: 6), random: Random(6));
      expect(chosen!.isYardExit, isTrue);
    });
  });

  group('it never returns an illegal move', () {
    test('across four thousand fuzzed positions', () {
      final random = Random(6525);
      var considered = 0;
      for (var i = 0; i < 4000; i++) {
        final progress = <int>[
          for (var id = 0; id < LudoBoard.pieceCount; id++)
            random.nextInt(LudoGeometry.homeProgress + 2) - 1,
        ];
        final board = LudoBoard(progress);
        final dice = random.nextInt(6) + 1;
        final seat = LudoSeat.values[random.nextInt(LudoSeat.values.length)];
        final game = gameWith(board, turn: seat, dice: dice, seats: LudoSeat.values);

        final legal = game.legalMoves;
        for (final bot in const [decisive, LudoBot.casual, LudoBot.sharp]) {
          final chosen = bot.choose(game, random: Random(i));
          if (legal.isEmpty) {
            expect(chosen, isNull, reason: 'invented a move from nothing');
            continue;
          }
          considered++;
          expect(legal, contains(chosen),
              reason: 'illegal move $chosen in:\n$board (dice $dice, '
                  '${seat.name})');
          // And it must survive being applied.
          expect(board.apply(chosen!), isNot(board));
        }
      }
      expect(considered, greaterThan(1000));
    });

    test('and returns null rather than guessing when it cannot move', () {
      final game = gameWith(LudoBoard.newGame(), dice: 3);
      expect(game.legalMoves, isEmpty);
      expect(decisive.choose(game, random: Random(7)), isNull);
      expect(LudoBot.casual.choose(game, random: Random(7)), isNull);
    });
  });

  group('complete games', () {
    test('forty seeded two-seat games all finish with a legal winner', () {
      for (var seed = 0; seed < 40; seed++) {
        final random = Random(seed);
        final finished =
            playOut(LudoGame.vsBots(botCount: 1), LudoBot.sharp, random);

        expect(finished.isOver, isTrue);
        expect(finished.winner, isNotNull);
        expect(finished.board.hasWon(finished.winner!), isTrue,
            reason: 'declared a winner without four pieces home');
        expect(finished.seats, contains(finished.winner));
        expectSaneBoard(finished.board);
      }
    });

    test('a full four-seat game finishes too, which Phase 2 will need', () {
      // The UI only offers one bot in Phase 1, but the model is already general —
      // this is the assertion that keeps it that way.
      for (var seed = 100; seed < 110; seed++) {
        final finished = playOut(
          LudoGame.vsBots(botCount: 3),
          LudoBot.casual,
          Random(seed),
        );
        expect(finished.winner, isNotNull);
        expect(finished.seats, LudoSeat.values);
        expectSaneBoard(finished.board);
      }
    });

    test('only one seat is ever declared the winner', () {
      final finished =
          playOut(LudoGame.vsBots(botCount: 3), LudoBot.sharp, Random(11));
      final finishers = [
        for (final seat in LudoSeat.values)
          if (finished.board.hasWon(seat)) seat,
      ];
      expect(finishers, [finished.winner],
          reason: 'the game must stop the moment the first seat is home');
    });

    test('the same seed plays the same game twice', () {
      LudoGame run() =>
          playOut(LudoGame.vsBots(botCount: 1), LudoBot.sharp, Random(99));
      final a = run();
      final b = run();
      expect(a.board, b.board);
      expect(a.winner, b.winner);
    });
  });

  group('the deliberate imperfection', () {
    test('a bot that always blunders is not the decisive one', () {
      const reckless = LudoBot(blunderChance: 1.0);
      const target = 5;
      final board = boardWith({
        piece(LudoSeat.red, 0): 2,
        piece(LudoSeat.red, 1): 30,
        piece(LudoSeat.red, 2): 40,
        piece(LudoSeat.yellow, 0): progressOnRing(LudoSeat.yellow, target),
      });
      final game = gameWith(board, dice: 3);

      // Over many seeds the reckless bot spreads across every legal move, while
      // the decisive one always takes the capture. That difference IS the
      // beatability.
      final recklessPicks = <int>{};
      for (var seed = 0; seed < 60; seed++) {
        recklessPicks.add(reckless.choose(game, random: Random(seed))!.pieceId);
        expect(decisive.choose(game, random: Random(seed))!.captures, isTrue);
      }
      expect(recklessPicks.length, greaterThan(1));
    });

    test('a forced position is played the same by every personality', () {
      // One legal move is not a decision, so no amount of blundering changes it —
      // and it must not consume a random draw either.
      final board = boardWith({piece(LudoSeat.red, 0): 53});
      final game = gameWith(board, dice: 3);
      expect(game.legalMoves, hasLength(1));
      for (final bot in const [
        decisive,
        LudoBot.casual,
        LudoBot.sharp,
        LudoBot(blunderChance: 1.0),
      ]) {
        expect(bot.choose(game, random: Random(1))!.finishes, isTrue);
      }
    });

    test('the presets differ in caution, not in the rules they obey', () {
      final board = boardWith({
        piece(LudoSeat.red, 0): 5,
        piece(LudoSeat.red, 1): 19,
        piece(LudoSeat.yellow, 0): progressOnRing(LudoSeat.yellow, 18),
      });
      final exposed = board.legalMoves(LudoSeat.red, 3)
          .firstWhere((m) => m.pieceId == piece(LudoSeat.red, 1));

      // The sharp bot marks the exposed landing down harder than the casual one.
      expect(
        LudoBot.sharp.score(board, LudoSeat.red, exposed),
        lessThan(LudoBot.casual.score(board, LudoSeat.red, exposed)),
      );
    });
  });
}
