/// A game of Ludo in progress: the board, whose turn it is, and the dice.
///
/// NO FLUTTER IMPORTS, DELIBERATELY — see `ludo_board.dart`. Holding the whole
/// game as one immutable value is what lets a test play thousands of complete
/// games (`test/ludo_bot_test.dart` does exactly that) without a widget tree, and
/// it means the screen owns a single field rather than six loosely-related ones.
///
/// THE TURN RULES ALL LIVE HERE, and none of them live in the board. The board
/// knows where pieces are and what a dice value permits; this class knows who
/// rolls next, when a roll is wasted, and when a turn is forfeited. Splitting them
/// that way keeps `LudoBoard.legalMoves` a pure function of (positions, dice) —
/// which is what makes it cheap enough for the bot to call repeatedly.
library;

import 'dart:math';

import 'ludo_board.dart';

/// How many sixes in a row cost a player the turn.
///
/// The classic penalty, and it is not decoration: without it a lucky streak has no
/// ceiling, and a bot that keeps rolling sixes would appear to be cheating.
const int kLudoMaxSixStreak = 3;

/// Why the current seat cannot act on the roll it just made.
enum LudoPassReason {
  /// The roll has moves available — nothing to pass.
  none,

  /// Three sixes in a row: the whole turn is forfeited, even though a 6 would
  /// otherwise be the most useful roll on the board.
  threeSixes,

  /// Nothing this seat owns can legally move that many squares — every piece is
  /// in the yard without a 6, or every piece would overshoot home.
  noLegalMove,
}

class LudoGame {
  const LudoGame({
    required this.board,
    required this.seats,
    required this.turn,
    this.dice,
    this.sixStreak = 0,
    this.winner,
  });

  /// A new game between [seats].
  ///
  /// Turn order follows the list, so it should be in clockwise seat order; the
  /// factories below build it that way.
  factory LudoGame.newGame({required List<LudoSeat> seats}) => LudoGame(
        board: LudoBoard.newGame(),
        seats: List<LudoSeat>.unmodifiable(seats),
        turn: seats.first,
      );

  /// A game with [seatCount] active seats (2, 3, or 4).
  ///
  /// 2 seats: Red and Yellow (diagonally opposite, standard physical board setup).
  /// 3 seats: Red, Green, and Yellow (three quadrants).
  /// 4 seats: Red, Green, Yellow, and Blue (all four quadrants).
  factory LudoGame.forSeats(int seatCount) {
    final count = seatCount.clamp(2, LudoBoard.seatCount);
    final seats = <LudoSeat>[LudoSeat.red];
    if (count >= 3) seats.add(LudoSeat.green);
    seats.add(LudoSeat.yellow);
    if (count >= 4) seats.add(LudoSeat.blue);
    // Clockwise, which is the order the board itself implies.
    seats.sort((a, b) => a.index.compareTo(b.index));
    return LudoGame.newGame(seats: seats);
  }

  /// A game of the human (always [LudoSeat.red], and always first to roll)
  /// against [botCount] bots.
  factory LudoGame.vsBots({required int botCount}) =>
      LudoGame.forSeats(botCount + 1);

  final LudoBoard board;

  /// The seats in play, in turn order. Seats absent from this list keep their
  /// pieces in their yard and never take a turn — see [LudoBoard].
  final List<LudoSeat> seats;

  final LudoSeat turn;

  /// The roll awaiting a move, or null when the current seat still has to roll.
  final int? dice;

  /// Consecutive sixes by the current seat. Reset whenever the turn changes or a
  /// non-six is rolled.
  final int sixStreak;

  /// The first seat to get all four pieces home, or null while the game runs.
  ///
  /// The game STOPS here rather than playing on for second and third place. A solo
  /// player against bots is asking one question — did I win — and continuing after
  /// it is answered turns the last minutes into a formality.
  final LudoSeat? winner;

  bool get isOver => winner != null;

  bool get awaitingRoll => dice == null && !isOver;

  /// The moves available to [turn] right now. Empty when a roll is still needed,
  /// when the game is over, or when the roll is unusable.
  List<LudoMove> get legalMoves {
    final value = dice;
    if (value == null || isOver) return const <LudoMove>[];
    if (sixStreak >= kLudoMaxSixStreak) return const <LudoMove>[];
    return board.legalMoves(turn, value);
  }

  /// Why this seat cannot act, if it cannot.
  LudoPassReason get passReason {
    if (dice == null || isOver) return LudoPassReason.none;
    if (sixStreak >= kLudoMaxSixStreak) return LudoPassReason.threeSixes;
    return board.legalMoves(turn, dice!).isEmpty
        ? LudoPassReason.noLegalMove
        : LudoPassReason.none;
  }

  /// True when the roll is spent and the turn has to move on.
  ///
  /// THE SCREEN DRIVES THIS RATHER THAN THE MODEL DOING IT SILENTLY. A turn that
  /// evaporates with no explanation looks broken, so [roll] stops here and leaves
  /// the caller to say "no move — passing" before calling [passTurn].
  bool get mustPass => passReason != LudoPassReason.none;

  /// The seat after [turn], skipping seats that are not playing.
  LudoSeat get nextSeat {
    final at = seats.indexOf(turn);
    if (at == -1) return seats.first;
    return seats[(at + 1) % seats.length];
  }

  bool get isHumanTurn => turn == LudoSeat.red;

  /// This seat has rolled [value].
  ///
  /// Deterministic on purpose so tests can drive an exact game; [rollWith] is the
  /// random entry point. Returns `this` unchanged for an impossible value or when
  /// a roll is not what the game is waiting for — the same refusal style as
  /// `TicTacToeBoard.place`, and it makes a double tap on the dice harmless.
  LudoGame rolled(int value) {
    if (isOver || dice != null) return this;
    if (value < 1 || value > 6) return this;
    return LudoGame(
      board: board,
      seats: seats,
      turn: turn,
      dice: value,
      sixStreak: value == LudoGeometry.yardExitRoll ? sixStreak + 1 : 0,
      winner: winner,
    );
  }

  /// Rolls a real die. [random] is injected so a test can pin the sequence, the
  /// same convention as `Game2048Board.spawn`.
  LudoGame rollWith(Random random) => rolled(random.nextInt(6) + 1);

  /// Plays [move], then either keeps the turn or hands it on.
  ///
  /// AN EXTRA TURN IS GRANTED FOR A SIX, A CAPTURE, OR A PIECE REACHING HOME —
  /// the three standard rewards. They stack with the six-streak counter rather
  /// than resetting it, which is what allows the third six to be caught.
  ///
  /// Returns `this` unchanged when the move is not currently legal. That is the
  /// guard against a queued tap arriving after the board moved on, and it is
  /// cheaper than making every caller re-validate.
  LudoGame play(LudoMove move) {
    if (isOver || dice == null || mustPass) return this;
    if (!legalMoves.contains(move)) return this;

    final next = board.apply(move);
    if (next == board) return this;

    final won = next.hasWon(turn);
    final extraTurn = dice == LudoGeometry.yardExitRoll ||
        move.captures ||
        move.finishes;

    return LudoGame(
      board: next,
      seats: seats,
      turn: extraTurn ? turn : nextSeat,
      dice: null,
      sixStreak: extraTurn ? sixStreak : 0,
      winner: won ? turn : null,
    );
  }

  /// Hands the turn on without moving. Only meaningful when [mustPass].
  LudoGame passTurn() {
    if (isOver) return this;
    return LudoGame(
      board: board,
      seats: seats,
      turn: nextSeat,
      dice: null,
      sixStreak: 0,
      winner: winner,
    );
  }

  LudoGame copyWith({
    LudoBoard? board,
    LudoSeat? turn,
    int? dice,
    bool clearDice = false,
    int? sixStreak,
    LudoSeat? winner,
  }) =>
      LudoGame(
        board: board ?? this.board,
        seats: seats,
        turn: turn ?? this.turn,
        dice: clearDice ? null : (dice ?? this.dice),
        sixStreak: sixStreak ?? this.sixStreak,
        winner: winner ?? this.winner,
      );

  @override
  String toString() => 'LudoGame(${turn.name}'
      '${dice == null ? ' to roll' : ' rolled $dice'}'
      '${sixStreak > 0 ? ', sixes $sixStreak' : ''}'
      '${winner == null ? '' : ', won by ${winner!.name}'})\n$board';
}
