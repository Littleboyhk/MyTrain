/// Classic Ludo geometry and rules, as pure data.
///
/// NO FLUTTER IMPORTS, DELIBERATELY — the same reasoning as
/// `game_2048_board.dart` and `tic_tac_toe_board.dart`. Ludo has more rules than
/// either (a yard, a shared ring, four private home columns, captures, exact
/// finishing rolls) and a rule is either true of every reachable position or it is
/// not true at all. Keeping this file free of widgets is what lets the whole rule
/// set — and a bot playing thousands of moves against itself — be asserted in a
/// plain unit test.
///
/// WHY ONE INTEGER PER PIECE. A piece's position is stored as its PROGRESS along
/// its own seat's path, not as a board coordinate:
///
///   -1        in the yard, waiting for a 6
///   0 .. 50   on the shared 52-cell ring, counted from this seat's own entry
///   51 .. 55  in this seat's private home column
///   56        home
///
/// Every rule then reduces to arithmetic on one number — "add the dice", "must
/// not exceed 56" — instead of a special case per quadrant. The four seats differ
/// only by where their entry sits on the ring, which [LudoGeometry.ringIndexOf]
/// applies. Grid coordinates are derived only when something has to be drawn.
///
/// WHAT IS DELIBERATELY NOT HERE (v1): BLOCKING. In many house rules two pieces
/// of the same colour on one square form a block that opponents may not pass.
/// This version does not implement it — pieces may share a square freely, and
/// legality is decided by the DESTINATION alone. Implementing blocking means
/// scanning every intermediate square of a move, which changes
/// [LudoBoard.legalMoves] from a per-piece calculation into a path walk; it is
/// deferred rather than forgotten. Nothing else in the rules depends on its
/// absence, so adding it later is a change to move generation only.
library;

/// The four seats, in CLOCKWISE board order starting at the top-left yard.
///
/// THE ORDER IS LOAD-BEARING TWICE. [LudoSeat.index] is both the number of 90°
/// rotations that maps red's quadrant onto this seat's, and the multiplier for its
/// ring entry (`index * 13`). Reordering this enum rotates the entire board, so it
/// is not a cosmetic list.
///
/// Colour names rather than "player 1..4" because the board itself is colour-coded
/// and a passenger reads it that way. The colours the UI paints them are
/// [LudoSeat]-keyed in the widget layer, not here — this file stays free of
/// anything drawable.
enum LudoSeat {
  red,
  green,
  yellow,
  blue;

  /// This seat's entry square as an index into [LudoGeometry.ring].
  int get ringEntry => index * LudoGeometry.seatSpacing;
}

/// Where the board's squares are, and how a seat's progress maps onto them.
///
/// EVERYTHING IS DERIVED FROM ONE QUADRANT. Red's thirteen ring squares, five
/// home-column squares and four yard slots are written out once; the other three
/// seats are those same lists rotated 90° about the centre. Typing all 52 ring
/// coordinates by hand is how a board ends up subtly bent — one transposed pair
/// and a piece teleports mid-lap, which is painful to spot by eye and trivial to
/// catch as a property (see `test/ludo_geometry_test.dart`).
class LudoGeometry {
  const LudoGeometry._();

  /// A classic board is 15x15 squares: four 6x6 yards, a three-wide cross between
  /// them, and a 3x3 centre.
  static const int gridSize = 15;

  /// Squares are addressed as ONE integer, `row * gridSize + col` — the same flat
  /// addressing `Game2048Board` uses for its grid, for the same reason: a square
  /// (and therefore a piece's destination) is a single value that a widget can key
  /// an animation on.
  static int cellAt(int row, int col) => row * gridSize + col;

  static int rowOf(int cell) => cell ~/ gridSize;
  static int colOf(int cell) => cell % gridSize;

  /// The shared ring is 52 squares and the four entries are evenly spaced.
  static const int ringLength = 52;
  static const int seatSpacing = ringLength ~/ 4; // 13

  /// How many ring squares a piece walks before turning into its home column:
  /// progress 0..50, so the ring accounts for 51 of the 57 positions.
  static const int ringSteps = 51;

  /// The private coloured run: progress 51..55.
  static const int homeColumnLength = 5;

  /// Progress of a finished piece. 51 ring squares + 5 column squares + home, so
  /// a piece needs 56 pips from its entry square to get home — the classic count.
  static const int homeProgress = ringSteps + homeColumnLength; // 56

  /// Progress of a piece still in the yard.
  static const int yardProgress = -1;

  /// Only a 6 lets a piece out of the yard.
  static const int yardExitRoll = 6;

  /// The centre square. Every seat's finished pieces end here; the widget fans
  /// them out so four pieces do not draw on top of each other.
  static const int homeCell = 7 * gridSize + 7;

  /// The shared ring, clockwise, starting at red's entry square.
  ///
  /// `static final` rather than `const` because it is built by rotation; it is
  /// computed once per isolate and never mutated.
  static final List<int> ring = _buildRing();

  /// Per seat, the five private home-column squares in travel order (progress
  /// 51..55).
  static final List<List<int>> homeColumns = _buildHomeColumns();

  /// Per seat, the four slots a waiting piece parks in inside its yard.
  static final List<List<int>> yardSlots = _buildYardSlots();

  /// Ring indices no capture may happen on: each seat's entry square, and the
  /// star square eight steps past it. Eight rather than some other offset because
  /// that is where the star is printed on a physical board — it gives a piece
  /// leaving the yard one reachable refuge.
  static final Set<int> safeRingIndices = _buildSafeRingIndices();

  /// Red's leg of the ring: the thirteen squares from its entry to just before
  /// green's.
  ///
  /// Read as a walk: out along the top lane of the left arm, up the left lane of
  /// the top arm, across the arm's tip.
  static List<int> _redRingLeg() => <int>[
        for (var col = 1; col <= 5; col++) cellAt(6, col),
        for (var row = 5; row >= 0; row--) cellAt(row, 6),
        cellAt(0, 7),
        cellAt(0, 8),
      ];

  /// One square turned 90° clockwise about the board centre.
  static int _rotate(int cell) =>
      cellAt(colOf(cell), gridSize - 1 - rowOf(cell));

  static List<int> _rotateAll(List<int> cells) =>
      [for (final cell in cells) _rotate(cell)];

  static List<int> _buildRing() {
    final out = <int>[];
    var leg = _redRingLeg();
    for (var quadrant = 0; quadrant < 4; quadrant++) {
      out.addAll(leg);
      leg = _rotateAll(leg);
    }
    return List<int>.unmodifiable(out);
  }

  static List<List<int>> _buildHomeColumns() {
    // Red leaves the ring at its tip square (7,0) and runs inwards along row 7.
    var column = <int>[for (var col = 1; col <= 5; col++) cellAt(7, col)];
    final out = <List<int>>[];
    for (var quadrant = 0; quadrant < 4; quadrant++) {
      out.add(List<int>.unmodifiable(column));
      column = _rotateAll(column);
    }
    return List<List<int>>.unmodifiable(out);
  }

  static List<List<int>> _buildYardSlots() {
    // A 2x2 arrangement inside the 6x6 yard, inset so the wells sit clear of the
    // yard's border.
    var slots = <int>[cellAt(1, 1), cellAt(1, 4), cellAt(4, 1), cellAt(4, 4)];
    final out = <List<int>>[];
    for (var quadrant = 0; quadrant < 4; quadrant++) {
      out.add(List<int>.unmodifiable(slots));
      slots = _rotateAll(slots);
    }
    return List<List<int>>.unmodifiable(out);
  }

  static Set<int> _buildSafeRingIndices() => Set<int>.unmodifiable(<int>{
        for (var seat = 0; seat < 4; seat++) ...[
          seat * seatSpacing,
          seat * seatSpacing + 8,
        ],
      });

  /// Where [progress] sits on the shared ring for [seat].
  ///
  /// Only meaningful for progress 0..[ringSteps] - 1; anything else is in the
  /// yard, a home column or home, none of which are shared squares.
  static int ringIndexOf(LudoSeat seat, int progress) =>
      (seat.ringEntry + progress) % ringLength;

  /// True when [progress] is a square other seats can reach — the only place a
  /// capture can happen.
  static bool isOnRing(int progress) =>
      progress >= 0 && progress < ringSteps;

  static bool isInHomeColumn(int progress) =>
      progress >= ringSteps && progress < homeProgress;

  /// True when a piece at [progress] cannot be captured: in the yard, on a safe
  /// ring square, inside its own home column, or home.
  static bool isProtected(LudoSeat seat, int progress) {
    if (progress == yardProgress || progress >= ringSteps) return true;
    return safeRingIndices.contains(ringIndexOf(seat, progress));
  }

  /// The board square a piece of [seat] with [progress] occupies.
  ///
  /// [yardSlot] is only consulted for a piece in the yard, so a caller that does
  /// not care which well it parks in can leave it at 0.
  static int cellOf(LudoSeat seat, int progress, {int yardSlot = 0}) {
    if (progress == yardProgress) {
      final slots = yardSlots[seat.index];
      return slots[yardSlot.clamp(0, slots.length - 1)];
    }
    if (progress >= homeProgress) return homeCell;
    if (isInHomeColumn(progress)) {
      return homeColumns[seat.index][progress - ringSteps];
    }
    return ring[ringIndexOf(seat, progress)];
  }

  /// The squares a piece visits moving from [from] to [to], excluding where it
  /// started.
  ///
  /// FOR THE ANIMATION, AND THAT IS WHY IT EXISTS. A piece must hop square by
  /// square: tweening straight from source to destination cuts the corner and
  /// sends the piece across the middle of the board, which reads as a bug. A yard
  /// exit is the one single-square case — there is no path out of a well.
  static List<int> pathCells(LudoSeat seat, int from, int to) {
    if (to <= from && from != yardProgress) return const [];
    if (from == yardProgress) return [cellOf(seat, 0)];
    return [for (var p = from + 1; p <= to; p++) cellOf(seat, p)];
  }
}

/// One move's outcome: which piece went where, and what that did to everyone
/// else.
///
/// THE `Move2048` ROLE. Like that class, this carries the CONSEQUENCES rather
/// than just the resulting board, because the widget layer needs them to animate:
/// [captured] is what flies back to a yard, [finishes] is what lands in the
/// centre, and [pieceId] is the identity that has to travel rather than
/// teleport. Recomputing any of it from a before/after diff would be guessing at
/// something the rules already knew.
class LudoMove {
  const LudoMove({
    required this.pieceId,
    required this.from,
    required this.to,
    this.captured = const <int>[],
  });

  /// Flat piece id: `seat.index * LudoBoard.piecesPerSeat + n`.
  final int pieceId;

  /// Progress before and after. [from] is [LudoGeometry.yardProgress] for a piece
  /// coming out of the yard.
  final int from;
  final int to;

  /// Piece ids sent back to their yards by this move, in ascending order.
  final List<int> captured;

  LudoSeat get seat => LudoBoard.seatOf(pieceId);

  bool get isYardExit => from == LudoGeometry.yardProgress;

  bool get finishes => to == LudoGeometry.homeProgress;

  bool get captures => captured.isNotEmpty;

  /// True when the piece leaves the shared ring for its private column on this
  /// move — the moment it stops being capturable.
  bool get entersHomeColumn =>
      from < LudoGeometry.ringSteps && to >= LudoGeometry.ringSteps;

  /// How far the piece advances. A yard exit counts as one step onto the entry
  /// square, which is what it costs on the board even though the 6 is spent.
  int get distance => isYardExit ? 1 : to - from;

  @override
  bool operator ==(Object other) =>
      other is LudoMove &&
      other.pieceId == pieceId &&
      other.from == from &&
      other.to == to &&
      other.captured.length == captured.length &&
      _sameCaptures(other.captured);

  bool _sameCaptures(List<int> others) {
    for (var i = 0; i < captured.length; i++) {
      if (captured[i] != others[i]) return false;
    }
    return true;
  }

  @override
  int get hashCode =>
      Object.hash(pieceId, from, to, Object.hashAll(captured));

  @override
  String toString() => 'LudoMove(${seat.name} piece $pieceId: $from -> $to'
      '${captures ? ', captures $captured' : ''})';
}

/// Where all sixteen pieces are, and what the rules allow from here.
///
/// Sixteen progress values in a flat list, indexed `seat.index * piecesPerSeat +
/// n`. Flat and index-addressed for the same reason as the other two games: a
/// piece's identity through a move is one integer, which is what the widget layer
/// animates and what a move refers to.
///
/// ALL FOUR SEATS ALWAYS EXIST HERE, even in a two-player game. Which seats are
/// actually playing is [LudoGame]'s business; an unused seat simply leaves its
/// four pieces in the yard forever, where they can never be captured, never win
/// and never appear in anyone's legal moves. That keeps a one-bot game and a
/// three-bot game the same data structure.
class LudoBoard {
  static const int seatCount = 4;
  static const int piecesPerSeat = 4;
  static const int pieceCount = seatCount * piecesPerSeat;

  const LudoBoard(this.progress);

  /// Progress per piece. See the file header for the encoding.
  final List<int> progress;

  /// A fresh board: every piece in its yard.
  factory LudoBoard.newGame() => LudoBoard(
        List<int>.filled(pieceCount, LudoGeometry.yardProgress),
      );

  static LudoSeat seatOf(int pieceId) =>
      LudoSeat.values[pieceId ~/ piecesPerSeat];

  /// Which of its seat's four pieces this is — also the yard well it parks in, so
  /// two waiting pieces never draw on top of each other.
  static int slotOf(int pieceId) => pieceId % piecesPerSeat;

  static List<int> piecesOf(LudoSeat seat) => [
        for (var n = 0; n < piecesPerSeat; n++) seat.index * piecesPerSeat + n,
      ];

  int progressOf(int pieceId) => progress[pieceId];

  bool isInYard(int pieceId) =>
      progress[pieceId] == LudoGeometry.yardProgress;

  bool isHome(int pieceId) => progress[pieceId] == LudoGeometry.homeProgress;

  bool isOnRing(int pieceId) => LudoGeometry.isOnRing(progress[pieceId]);

  /// The board square a piece occupies, for drawing.
  int cellOf(int pieceId) => LudoGeometry.cellOf(
        seatOf(pieceId),
        progress[pieceId],
        yardSlot: slotOf(pieceId),
      );

  int homeCount(LudoSeat seat) {
    var count = 0;
    for (final id in piecesOf(seat)) {
      if (isHome(id)) count++;
    }
    return count;
  }

  bool hasWon(LudoSeat seat) => homeCount(seat) == piecesPerSeat;

  /// How many of [seat]'s pieces are out on the ring — its mobility, which is
  /// what the bot weighs when deciding whether a 6 is better spent leaving the
  /// yard than advancing.
  int ringCount(LudoSeat seat) {
    var count = 0;
    for (final id in piecesOf(seat)) {
      if (isOnRing(id)) count++;
    }
    return count;
  }

  /// Every piece standing on [ringIndex], any seat.
  List<int> piecesOnRingIndex(int ringIndex) {
    final out = <int>[];
    for (var id = 0; id < pieceCount; id++) {
      final p = progress[id];
      if (!LudoGeometry.isOnRing(p)) continue;
      if (LudoGeometry.ringIndexOf(seatOf(id), p) == ringIndex) out.add(id);
    }
    return out;
  }

  /// Opponent pieces standing on [ringIndex].
  List<int> enemiesOnRingIndex(int ringIndex, LudoSeat seat) => [
        for (final id in piecesOnRingIndex(ringIndex))
          if (seatOf(id) != seat) id,
      ];

  /// The legal moves for [seat] with [dice].
  ///
  /// IDENTICAL MOVES ARE COLLAPSED. Four pieces in the yard and a 6 is ONE
  /// choice, not four — the pieces are interchangeable, and offering four
  /// identical options would both confuse the "only one legal move, play it
  /// automatically" shortcut and make the bot weigh the same move four times. The
  /// lowest piece id wins, so the result is deterministic.
  ///
  /// Returns an empty list when the seat cannot move at all, which is the signal
  /// the turn passes — see [LudoGame].
  List<LudoMove> legalMoves(LudoSeat seat, int dice) {
    if (dice < 1 || dice > 6) return const <LudoMove>[];

    final out = <LudoMove>[];
    final seen = <int>{};
    for (final id in piecesOf(seat)) {
      final from = progress[id];
      if (from == LudoGeometry.homeProgress) continue;

      final int to;
      if (from == LudoGeometry.yardProgress) {
        // Only a 6 opens the yard.
        if (dice != LudoGeometry.yardExitRoll) continue;
        to = 0;
      } else {
        to = from + dice;
        // EXACT ROLL TO FINISH: overshooting home is not a move at all, which is
        // what makes the last stretch of a game tense.
        if (to > LudoGeometry.homeProgress) continue;
      }

      // Two of this seat's pieces on the same square produce the same move.
      if (!seen.add(from)) continue;
      out.add(_moveFor(id, seat, from, to));
    }
    return out;
  }

  LudoMove _moveFor(int pieceId, LudoSeat seat, int from, int to) {
    return LudoMove(
      pieceId: pieceId,
      from: from,
      to: to,
      captured: _capturesAt(seat, to),
    );
  }

  /// Who gets sent home by a piece of [seat] landing on [to].
  ///
  /// Captures happen ONLY on shared ring squares that are not safe. A safe square
  /// holds any number of pieces of any colour side by side — that is the whole
  /// point of it — and a home column belongs to one seat, so nothing can be met
  /// there.
  List<int> _capturesAt(LudoSeat seat, int to) {
    if (!LudoGeometry.isOnRing(to)) return const <int>[];
    final ringIndex = LudoGeometry.ringIndexOf(seat, to);
    if (LudoGeometry.safeRingIndices.contains(ringIndex)) return const <int>[];
    final victims = enemiesOnRingIndex(ringIndex, seat);
    return victims.isEmpty ? const <int>[] : List<int>.unmodifiable(victims);
  }

  /// The board after [move].
  ///
  /// Returns `this` unchanged when the move does not describe this board — the
  /// same refusal as `TicTacToeBoard.place` on a taken cell. A stale move can
  /// arrive from a queued animation or a double tap, and applying it would move a
  /// piece that has since moved.
  LudoBoard apply(LudoMove move) {
    if (move.pieceId < 0 || move.pieceId >= pieceCount) return this;
    if (progress[move.pieceId] != move.from) return this;

    final next = List<int>.of(progress);
    next[move.pieceId] = move.to;
    for (final victim in move.captured) {
      if (victim < 0 || victim >= pieceCount) continue;
      next[victim] = LudoGeometry.yardProgress;
    }
    return LudoBoard(next);
  }

  /// Serialised form, for a future "resume this game" payload. Deliberately the
  /// same shape as `Game2048Board.toJson`: the raw cell list, nothing derived.
  List<int> toJson() => List<int>.unmodifiable(progress);

  /// Rebuilds a board from [toJson], or null when the payload is not a usable
  /// board. Null rather than a partial board, so a corrupt preference cannot
  /// resume into a game with a piece nowhere on it.
  static LudoBoard? tryFromJson(dynamic raw) {
    if (raw is! List || raw.length != pieceCount) return null;
    final out = <int>[];
    for (final value in raw) {
      final n = value is num ? value.toInt() : int.tryParse('$value');
      if (n == null ||
          n < LudoGeometry.yardProgress ||
          n > LudoGeometry.homeProgress) {
        return null;
      }
      out.add(n);
    }
    return LudoBoard(out);
  }

  @override
  bool operator ==(Object other) {
    if (other is! LudoBoard) return false;
    for (var i = 0; i < pieceCount; i++) {
      if (progress[i] != other.progress[i]) return false;
    }
    return true;
  }

  @override
  int get hashCode => Object.hashAll(progress);

  @override
  String toString() {
    final parts = <String>[];
    for (final seat in LudoSeat.values) {
      final values = [for (final id in piecesOf(seat)) progress[id]].join(',');
      parts.add('${seat.name}: $values');
    }
    return parts.join(' | ');
  }
}
