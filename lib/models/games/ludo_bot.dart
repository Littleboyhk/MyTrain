/// A Ludo opponent that plays by judgement rather than by search.
///
/// NO FLUTTER IMPORTS, DELIBERATELY — see `ludo_board.dart`. A bot that can be
/// driven from a plain test is a bot whose behaviour can be stated as claims
/// ("it always takes a capture", "it never returns an illegal move") and checked
/// over thousands of positions instead of over the three games someone played by
/// hand.
///
/// WHY THERE IS NO GAME TREE HERE, unlike `TicTacToeBoard.bestMove`. Tic-tac-toe
/// has one legal move set per position and 9! orderings, so exhaustive search is
/// both possible and correct. Ludo's next position depends on a die: every reply
/// branches six ways before the opponent has chosen anything, and two plies of
/// that is already 36 boards per candidate for a result the dice will overrule.
/// Depth buys nothing measurable, so this scores the moves available NOW and picks
/// among them.
///
/// AND WHY IT IS DELIBERATELY IMPERFECT. An opponent that always plays the best
/// move it can see is not the goal — a beatable, slightly human one is. Two knobs
/// do that without weakening the judgement itself: [blunderChance] takes a random
/// legal move outright, and [secondBestChance] takes the runner-up. Both are read
/// from an injected [Random], so a test can pin every decision.
library;

import 'dart:math';

import 'ludo_board.dart';
import 'ludo_game.dart';

class LudoBot {
  const LudoBot({
    this.captureWeight = 1.0,
    this.cautionWeight = 1.0,
    this.blunderChance = 0.12,
    this.secondBestChance = 0.18,
  });

  /// A relaxed opponent: takes more chances, punishes fewer mistakes.
  static const LudoBot casual = LudoBot(
    cautionWeight: 0.6,
    blunderChance: 0.22,
    secondBestChance: 0.24,
  );

  /// A tighter opponent. Still not perfect — nothing here searches — but it
  /// rarely leaves a piece where it can be taken.
  static const LudoBot sharp = LudoBot(
    cautionWeight: 1.2,
    blunderChance: 0.05,
    secondBestChance: 0.10,
  );

  /// How much the bot enjoys taking pieces. Not lowered below 1.0 by any preset:
  /// see [kCaptureBase] for why capture dominance is structural.
  final double captureWeight;

  /// How much it dislikes leaving a piece where it can be taken.
  final double cautionWeight;

  /// Probability of ignoring its own judgement and playing at random. The main
  /// reason a human can beat this.
  final double blunderChance;

  /// Probability of taking the second-best move when there is one. Reads as a
  /// player who saw the good move and chose differently, rather than as noise.
  final double secondBestChance;

  // ---------------------------------------------------------------------------
  // Scoring weights. All in one currency: "points of goodness for this move".
  // ---------------------------------------------------------------------------

  /// A capture outranks every other kind of move BY CONSTRUCTION, and that is a
  /// deliberate design choice rather than a tuned number. Sending a piece home is
  /// the only move that both destroys an opponent's whole investment and earns
  /// another roll, and no combination of the terms below can add up to it — which
  /// is what makes "the bot always takes a capture when one is available" a
  /// property worth testing instead of a tendency.
  ///
  /// The SIZE of the reward still matters: [kCapturePerStep] scales it by how far
  /// the victim had travelled, so with two captures on offer the bot takes the one
  /// that hurts more.
  static const double kCaptureBase = 260;
  static const double kCapturePerStep = 2.0;

  /// Getting a piece home. Ranked below a capture, above everything else.
  static const double kFinish = 95;

  /// Turning off the shared ring into the private column — the point after which
  /// the piece can never be sent back.
  static const double kEnterHomeColumn = 55;

  /// Spending a 6 on the yard rather than on advancing.
  static const double kYardExit = 40;

  /// Added when the seat has almost nothing out. A bot with one piece on the board
  /// has one thing to do per turn and cannot answer a threat; getting a second out
  /// matters more than another few squares of progress.
  static const double kYardExitStarved = 30;

  /// Landing somewhere no opponent can take it.
  static const double kSafeLanding = 22;

  /// How much of the danger a piece is currently in counts as a reason to move
  /// THAT piece. Below 1.0 because escaping is worth less than not being there.
  static const double kEscapeFactor = 0.7;

  /// Per opponent that could reach the square, up to [kMaxCountedThreats].
  static const double kRiskPerThreat = 14;

  /// Risk also scales with what is at stake: a piece four squares from home is
  /// worth far more than one that just left the yard.
  static const double kRiskPerOwnProgress = 0.45;

  /// Threats are counted to a ceiling. Three guns pointed at a square and six are
  /// the same decision, and an uncapped sum would let a crowded board outweigh a
  /// capture — see [kCaptureBase].
  static const int kMaxCountedThreats = 3;

  /// A mild preference for advancing the piece that is already furthest, which is
  /// what stops four pieces crawling forward in a clump.
  static const double kProgressWeight = 0.35;

  /// The move this bot would play, or null when there is nothing to play.
  ///
  /// [random] is injected for the same reason as `Game2048Board.spawn`'s: a
  /// seeded bot plays a reproducible game, which is what makes the "a whole game
  /// always terminates" property testable.
  LudoMove? choose(LudoGame game, {Random? random}) {
    final moves = game.legalMoves;
    if (moves.isEmpty) return null;
    // One option is not a decision — and skipping the dice draw here keeps a
    // seeded sequence stable when a position happens to be forced.
    if (moves.length == 1) return moves.first;

    final rng = random ?? Random();
    if (blunderChance > 0 && rng.nextDouble() < blunderChance) {
      return moves[rng.nextInt(moves.length)];
    }

    final ranked = rank(game.board, game.turn, moves);
    if (ranked.length >= 2 &&
        secondBestChance > 0 &&
        rng.nextDouble() < secondBestChance) {
      return ranked[1];
    }
    return ranked.first;
  }

  /// [moves], best first.
  ///
  /// Ties break towards the lowest piece id so the ordering is total: without
  /// that, two equally-scored moves could swap between runs and a seeded game
  /// would stop being reproducible.
  List<LudoMove> rank(LudoBoard board, LudoSeat seat, List<LudoMove> moves) {
    final scored = [
      for (final move in moves) (move: move, score: score(board, seat, move)),
    ];
    scored.sort((a, b) {
      final byScore = b.score.compareTo(a.score);
      return byScore != 0 ? byScore : a.move.pieceId.compareTo(b.move.pieceId);
    });
    return [for (final entry in scored) entry.move];
  }

  /// How good [move] looks to [seat] from [board].
  ///
  /// Public because the tests assert on it directly — a preference is easier to
  /// state as "this move scores higher than that one" than to infer from which
  /// move came back.
  double score(LudoBoard board, LudoSeat seat, LudoMove move) {
    var total = 0.0;

    for (final victim in move.captured) {
      total += (kCaptureBase + kCapturePerStep * board.progressOf(victim)) *
          captureWeight;
    }

    if (move.finishes) {
      total += kFinish;
    } else if (move.entersHomeColumn) {
      total += kEnterHomeColumn;
    }

    if (move.isYardExit) {
      total += kYardExit;
      if (board.ringCount(seat) <= 1) total += kYardExitStarved;
    }

    if (!move.finishes && LudoGeometry.isProtected(seat, move.to)) {
      total += kSafeLanding;
    }

    // Getting out of trouble is a reason to prefer this piece over another.
    total += threatTo(board, seat, move.from) * kEscapeFactor;

    // Danger at the destination is measured on the board AFTER the move, which
    // matters: a capture removes the very piece that was covering the square, and
    // scoring the "before" board would talk the bot out of taking it.
    final after = board.apply(move);
    total -= threatTo(after, seat, move.to) * cautionWeight;

    if (move.to > 0) total += kProgressWeight * move.to;

    return total;
  }

  /// How exposed a piece of [seat] at [progress] is.
  ///
  /// Counts the opponents that could land on it with one roll — an opponent 1 to 6
  /// squares behind on the shared ring, that would still be on the ring when it
  /// got there. It does NOT weigh each by its 1-in-6 chance: the useful signal is
  /// "how many ways can this go wrong", and every extra gun is another sixth.
  ///
  /// Zero for anything that cannot be taken at all — the yard, a safe square, a
  /// home column, home.
  double threatTo(LudoBoard board, LudoSeat seat, int progress) {
    if (LudoGeometry.isProtected(seat, progress)) return 0;

    final target = LudoGeometry.ringIndexOf(seat, progress);
    var guns = 0;
    for (var id = 0; id < LudoBoard.pieceCount; id++) {
      if (LudoBoard.seatOf(id) == seat) continue;
      final enemy = board.progressOf(id);
      if (!LudoGeometry.isOnRing(enemy)) continue;

      final enemySeat = LudoBoard.seatOf(id);
      final from = LudoGeometry.ringIndexOf(enemySeat, enemy);
      final gap = (target - from + LudoGeometry.ringLength) %
          LudoGeometry.ringLength;
      if (gap < 1 || gap > 6) continue;
      // It has to be able to get there: a piece close to its own turn-off leaves
      // the ring instead of continuing round it.
      if (enemy + gap >= LudoGeometry.ringSteps) continue;
      guns++;
    }
    if (guns == 0) return 0;

    final counted = guns > kMaxCountedThreats ? kMaxCountedThreats : guns;
    return counted * kRiskPerThreat + kRiskPerOwnProgress * progress;
  }
}
