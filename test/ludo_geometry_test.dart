// The Ludo board's geometry, asserted as properties rather than eyeballed.
//
// WHY THIS FILE IS THE FIRST ONE. The 52 ring squares are built by rotating red's
// thirteen (see [LudoGeometry]), which is a small amount of code standing in for a
// large amount of hand-typed coordinate data. That trade is only worth taking if
// the result is checked: a single transposed row/col produces a board that looks
// almost right and teleports a piece halfway through a lap, which is close to
// impossible to spot by playing and trivial to state as a property.
//
// THE ONE SURPRISE, DOCUMENTED HERE BECAUSE IT LOOKS LIKE A BUG: a classic board's
// ring is NOT orthogonally connected all the way round. At each of the four corners
// beside the centre, the path steps diagonally — the last square of one arm's lane
// touches the first square of the next arm's lane only at a corner. That is how a
// physical board is drawn, so the test below allows exactly four diagonal steps and
// pins where they are, rather than pretending they do not exist.
import 'package:flutter_test/flutter_test.dart';
import 'package:my_train/models/games/ludo_board.dart';

int _row(int cell) => LudoGeometry.rowOf(cell);
int _col(int cell) => LudoGeometry.colOf(cell);

/// Manhattan step between two squares.
int _step(int a, int b) => (_row(a) - _row(b)).abs() + (_col(a) - _col(b)).abs();

bool _orthogonal(int a, int b) => _step(a, b) == 1;

bool _diagonal(int a, int b) =>
    (_row(a) - _row(b)).abs() == 1 && (_col(a) - _col(b)).abs() == 1;

/// True when the square is inside the 3x3 centre.
bool _isCentre(int cell) =>
    _row(cell) >= 6 && _row(cell) <= 8 && _col(cell) >= 6 && _col(cell) <= 8;

/// The 6x6 yard quadrant a seat owns, as (rowStart, colStart).
({int row, int col}) _yardOrigin(LudoSeat seat) => switch (seat) {
      LudoSeat.red => (row: 0, col: 0),
      LudoSeat.green => (row: 0, col: 9),
      LudoSeat.yellow => (row: 9, col: 9),
      LudoSeat.blue => (row: 9, col: 0),
    };

void main() {
  group('the shared ring', () {
    test('is 52 distinct squares, all on the board', () {
      expect(LudoGeometry.ring, hasLength(LudoGeometry.ringLength));
      expect(LudoGeometry.ring.toSet(), hasLength(LudoGeometry.ringLength),
          reason: 'a repeated square means the rotation overlapped itself');
      for (final cell in LudoGeometry.ring) {
        expect(cell, inInclusiveRange(0, LudoGeometry.gridSize * LudoGeometry.gridSize - 1));
      }
    });

    test('never runs through the centre or a home column', () {
      for (final cell in LudoGeometry.ring) {
        expect(_isCentre(cell), isFalse,
            reason: 'ring square ${_row(cell)},${_col(cell)} is in the centre');
      }
      for (final column in LudoGeometry.homeColumns) {
        for (final cell in column) {
          expect(LudoGeometry.ring, isNot(contains(cell)),
              reason: 'a home column square is also on the shared ring');
        }
      }
    });

    test('is a closed loop that steps one square at a time', () {
      final diagonals = <int>[];
      for (var i = 0; i < LudoGeometry.ringLength; i++) {
        final a = LudoGeometry.ring[i];
        final b = LudoGeometry.ring[(i + 1) % LudoGeometry.ringLength];
        if (_orthogonal(a, b)) continue;
        expect(_diagonal(a, b), isTrue,
            reason: 'ring index $i jumps from ${_row(a)},${_col(a)} to '
                '${_row(b)},${_col(b)} — that is not a step');
        diagonals.add(i);
      }
      // The four corner turns beside the centre, and nothing else. See the file
      // header: this is the physical board's own shape.
      expect(diagonals, [4, 17, 30, 43]);
    });

    test('every diagonal step happens at a corner of the centre', () {
      for (final i in const [4, 17, 30, 43]) {
        final a = LudoGeometry.ring[i];
        final b = LudoGeometry.ring[i + 1];
        // The square they cut across is the centre's corner.
        final shared = LudoGeometry.cellAt(_row(a), _col(b));
        final alternative = LudoGeometry.cellAt(_row(b), _col(a));
        expect(_isCentre(shared) || _isCentre(alternative), isTrue,
            reason: 'the turn at ring index $i is not beside the centre');
      }
    });
  });

  group('the four seats', () {
    test('enter 13 squares apart, in clockwise order', () {
      expect(LudoSeat.red.ringEntry, 0);
      expect(LudoSeat.green.ringEntry, 13);
      expect(LudoSeat.yellow.ringEntry, 26);
      expect(LudoSeat.blue.ringEntry, 39);
    });

    test('each entry square sits against its own yard', () {
      for (final seat in LudoSeat.values) {
        final entry = LudoGeometry.cellOf(seat, 0);
        final yard = _yardOrigin(seat);
        // The entry is one square outside the 6x6 yard, on the lane that runs
        // alongside it — so it is within one square of the yard's block.
        final nearRow = _row(entry) >= yard.row - 1 && _row(entry) <= yard.row + 6;
        final nearCol = _col(entry) >= yard.col - 1 && _col(entry) <= yard.col + 6;
        expect(nearRow && nearCol, isTrue,
            reason: '${seat.name} enters at ${_row(entry)},${_col(entry)}, which '
                'is not beside its own yard');
      }
    });

    test('the whole path is the previous seat rotated 90 degrees', () {
      // The generator's promise, stated as a property: red's path turned four
      // times returns to itself, and every seat's square N is the previous
      // seat's square N rotated.
      for (var i = 0; i < LudoSeat.values.length - 1; i++) {
        final seat = LudoSeat.values[i];
        final next = LudoSeat.values[i + 1];
        for (var progress = 0; progress <= LudoGeometry.homeProgress; progress++) {
          final a = LudoGeometry.cellOf(seat, progress);
          final rotated = LudoGeometry.cellAt(
            _col(a),
            LudoGeometry.gridSize - 1 - _row(a),
          );
          expect(LudoGeometry.cellOf(next, progress), rotated,
              reason: '${next.name} at progress $progress is not ${seat.name} '
                  'rotated');
        }
      }
    });
  });

  group('home columns', () {
    test('are five private squares per seat, none shared', () {
      expect(LudoGeometry.homeColumns, hasLength(LudoBoard.seatCount));
      final all = <int>{};
      for (final column in LudoGeometry.homeColumns) {
        expect(column, hasLength(LudoGeometry.homeColumnLength));
        for (final cell in column) {
          expect(all.add(cell), isTrue,
              reason: 'two seats claim the same home-column square');
        }
      }
    });

    test('meet the ring exactly where the piece turns off', () {
      for (final seat in LudoSeat.values) {
        // Progress 50 is the last ring square; 51 is the first column square.
        final lastRing = LudoGeometry.cellOf(seat, LudoGeometry.ringSteps - 1);
        final firstColumn = LudoGeometry.cellOf(seat, LudoGeometry.ringSteps);
        expect(_orthogonal(lastRing, firstColumn), isTrue,
            reason: '${seat.name} leaves the ring by jumping, not stepping');

        // And that turn-off is the arm's tip square, 50 steps from its entry.
        expect(LudoGeometry.ring[LudoGeometry.ringIndexOf(seat, 50)], lastRing);
      }
    });

    test('run inwards and finish against the centre', () {
      for (final seat in LudoSeat.values) {
        for (var p = LudoGeometry.ringSteps;
            p < LudoGeometry.homeProgress - 1;
            p++) {
          expect(
            _orthogonal(
              LudoGeometry.cellOf(seat, p),
              LudoGeometry.cellOf(seat, p + 1),
            ),
            isTrue,
            reason: '${seat.name} home column is not contiguous at $p',
          );
        }
        final last = LudoGeometry.cellOf(seat, LudoGeometry.homeProgress - 1);
        // The final column square touches the centre block it feeds into.
        final neighbours = [
          LudoGeometry.cellAt(_row(last) + 1, _col(last)),
          LudoGeometry.cellAt(_row(last) - 1, _col(last)),
          LudoGeometry.cellAt(_row(last), _col(last) + 1),
          LudoGeometry.cellAt(_row(last), _col(last) - 1),
        ];
        expect(neighbours.any(_isCentre), isTrue,
            reason: '${seat.name} home column does not reach the centre');
      }
    });

    test('a finished piece is on the centre square', () {
      for (final seat in LudoSeat.values) {
        expect(LudoGeometry.cellOf(seat, LudoGeometry.homeProgress),
            LudoGeometry.homeCell);
      }
    });
  });

  group('yards', () {
    test('give each seat four wells inside its own quadrant', () {
      final all = <int>{};
      for (final seat in LudoSeat.values) {
        final slots = LudoGeometry.yardSlots[seat.index];
        expect(slots, hasLength(LudoBoard.piecesPerSeat));
        final yard = _yardOrigin(seat);
        for (final cell in slots) {
          expect(all.add(cell), isTrue, reason: 'two seats share a yard well');
          expect(_row(cell), inInclusiveRange(yard.row, yard.row + 5));
          expect(_col(cell), inInclusiveRange(yard.col, yard.col + 5));
          expect(LudoGeometry.ring, isNot(contains(cell)));
        }
      }
    });

    test('a waiting piece parks in the well matching its slot', () {
      for (final seat in LudoSeat.values) {
        final slots = LudoGeometry.yardSlots[seat.index];
        for (var n = 0; n < LudoBoard.piecesPerSeat; n++) {
          expect(
            LudoGeometry.cellOf(seat, LudoGeometry.yardProgress, yardSlot: n),
            slots[n],
            reason: 'four waiting pieces must not stack in one well',
          );
        }
      }
    });
  });

  group('safe squares', () {
    test('are the four entries and the four stars', () {
      expect(LudoGeometry.safeRingIndices, hasLength(8));
      for (final seat in LudoSeat.values) {
        expect(LudoGeometry.safeRingIndices, contains(seat.ringEntry));
        expect(LudoGeometry.safeRingIndices, contains(seat.ringEntry + 8));
      }
    });

    test('a piece is protected in the yard, on a star, in its column and home',
        () {
      // The four states no capture can touch, and one that it can.
      expect(LudoGeometry.isProtected(LudoSeat.red, LudoGeometry.yardProgress),
          isTrue);
      expect(LudoGeometry.isProtected(LudoSeat.red, 0), isTrue); // own entry
      expect(LudoGeometry.isProtected(LudoSeat.red, 8), isTrue); // star
      expect(LudoGeometry.isProtected(LudoSeat.red, 51), isTrue); // column
      expect(LudoGeometry.isProtected(LudoSeat.red, LudoGeometry.homeProgress),
          isTrue);
      expect(LudoGeometry.isProtected(LudoSeat.red, 5), isFalse);
    });

    test('every seat sees the same eight safe squares on the board', () {
      // Safety is a property of the SQUARE, not of who is standing on it, so all
      // four seats must agree about which board squares are safe.
      final byRed = {
        for (var p = 0; p < LudoGeometry.ringSteps; p++)
          if (LudoGeometry.isProtected(LudoSeat.red, p))
            LudoGeometry.cellOf(LudoSeat.red, p),
      };
      for (final seat in LudoSeat.values.skip(1)) {
        final mine = {
          for (var p = 0; p < LudoGeometry.ringSteps; p++)
            if (LudoGeometry.isProtected(seat, p)) LudoGeometry.cellOf(seat, p),
        };
        expect(mine, byRed);
      }
      expect(byRed, hasLength(8));
    });
  });

  group('the path a piece walks, which the animation follows', () {
    test('a yard exit is one hop onto the entry square', () {
      final path = LudoGeometry.pathCells(LudoSeat.red, LudoGeometry.yardProgress, 0);
      expect(path, [LudoGeometry.cellOf(LudoSeat.red, 0)]);
    });

    test('a roll of six is six hops, in order, ending on the destination', () {
      final path = LudoGeometry.pathCells(LudoSeat.red, 10, 16);
      expect(path, hasLength(6));
      expect(path.last, LudoGeometry.cellOf(LudoSeat.red, 16));
      for (var i = 0; i < path.length; i++) {
        expect(path[i], LudoGeometry.cellOf(LudoSeat.red, 11 + i));
      }
    });

    test('a move into the home column hops through the turn, not across it', () {
      // Progress 49 -> 52 crosses the ring's end and enters the column. Every
      // hop must be a real neighbouring square, or the piece cuts the corner.
      final path = LudoGeometry.pathCells(LudoSeat.red, 49, 52);
      expect(path, hasLength(3));
      var previous = LudoGeometry.cellOf(LudoSeat.red, 49);
      for (final cell in path) {
        expect(_orthogonal(previous, cell) || _diagonal(previous, cell), isTrue,
            reason: 'the hop to ${_row(cell)},${_col(cell)} is not a step');
        previous = cell;
      }
    });

    test('a move that goes nowhere has no path', () {
      expect(LudoGeometry.pathCells(LudoSeat.red, 10, 10), isEmpty);
      expect(LudoGeometry.pathCells(LudoSeat.red, 10, 4), isEmpty);
    });
  });
}
