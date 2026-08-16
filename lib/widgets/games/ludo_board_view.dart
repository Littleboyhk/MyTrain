import 'dart:math';

import 'package:flutter/material.dart';

import '../../models/games/ludo_board.dart';
import '../../models/games/ludo_game.dart';
import '../../theme/games_theme.dart';
import '../../theme/motion.dart';
import '../../utils/haptics.dart';

/// The colour of a seat.
///
/// A DOCUMENTED EXCEPTION that has now become the rule. When the games shared the
/// app's design system, this function pulled [GlassTheme]'s status tokens and the
/// note here argued that four-way distinguishability made hue structural rather
/// than decorative. That argument stands — but the tokens were tuned to sit quietly
/// inside a glass card, which produced a muted board that happened to have four
/// colours in it.
///
/// The Games section no longer belongs to that system (see `games_theme.dart`), so
/// these are the real thing: four saturated primaries off a physical Ludo board.
/// Nothing about the reasoning changed; the palette it points at did.
Color ludoSeatColor(LudoSeat seat) => LudoPalette.seats[seat.index];

/// The board, and the sixteen pieces on it.
///
/// TWO LAYERS, FOR TWO DIFFERENT REASONS.
///
///  * The BOARD is a [CustomPaint]. It never changes except with the seats in
///    play, and drawing 52 ring squares, four yards, four home columns and the
///    centre as widgets would be roughly 200 of them competing for layout on every
///    frame.
///  * The PIECES are widgets in a [Stack]. They have to move and be tapped:
///    [AnimatedPositioned] does the first for free, and hit-testing gives the
///    second for free. Doing either inside a painter means hand-rolling animation
///    and hit regions that Flutter already has.
///
/// The widget draws what it is told and reports taps. It decides nothing about
/// legality — [movablePieces] and [destinationCell] arrive already worked out.
class LudoBoardView extends StatelessWidget {
  const LudoBoardView({
    super.key,
    required this.game,
    required this.pieceCells,
    this.movablePieces = const <int>{},
    this.selectedPiece,
    this.destinationCell,
    this.onPieceTap,
    this.onDestinationTap,
  });

  final LudoGame game;

  /// Where each piece should be DRAWN, as a flat board cell.
  ///
  /// Not read off the board, and that is the point: mid-hop a piece is between
  /// squares of a move the rules have not applied yet, so the screen supplies the
  /// display position and keeps `LudoBoard` free of animation state.
  final Map<int, int> pieceCells;

  /// Pieces the current roll can legally move. Only these are tappable.
  final Set<int> movablePieces;

  final int? selectedPiece;

  /// Where the selected piece would land, drawn as a ghost so the player can see
  /// the move before committing to it.
  final int? destinationCell;

  final ValueChanged<int>? onPieceTap;
  final VoidCallback? onDestinationTap;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final side = constraints.maxWidth;
        final cell = side / LudoGeometry.gridSize;
        final pieceSize = cell * 0.78;

        // A piece's tap target is deliberately larger than the piece: at this
        // board size a pawn is about 17dp, well under the 44dp a fingertip
        // expects, and Ludo is played by tapping pieces.
        final tapSize = cell * 1.6;

        final fanned = _fanOffsets(cell);

        return SizedBox(
          width: side,
          height: side,
          child: Stack(
            clipBehavior: Clip.none,
            children: [
              Positioned.fill(
                child: CustomPaint(
                  painter: _LudoBoardPainter(seats: game.seats),
                ),
              ),

              if (destinationCell != null) _ghost(cell, pieceSize, destinationCell!),

              // Non-movable pieces first so a movable one is always on top and
              // wins an overlapping tap.
              for (final entry in _pieceOrder())
                _piece(
                  pieceId: entry,
                  cell: cell,
                  pieceSize: pieceSize,
                  tapSize: tapSize,
                  offset: fanned[entry] ?? Offset.zero,
                ),
            ],
          ),
        );
      },
    );
  }

  /// Pieces of seats in play, movable ones last.
  List<int> _pieceOrder() {
    final ids = <int>[
      for (final seat in game.seats) ...LudoBoard.piecesOf(seat),
    ];
    ids.sort((a, b) {
      final aMovable = movablePieces.contains(a) ? 1 : 0;
      final bMovable = movablePieces.contains(b) ? 1 : 0;
      return aMovable != bMovable ? aMovable - bMovable : a - b;
    });
    return ids;
  }

  /// Nudges pieces that share a square so four tokens do not draw as one.
  ///
  /// Finished pieces are pushed towards their own side of the centre as well, so
  /// each seat's completed set reads as belonging to that colour rather than as a
  /// pile in the middle.
  Map<int, Offset> _fanOffsets(double cell) {
    final byCell = <int, List<int>>{};
    for (final seat in game.seats) {
      for (final id in LudoBoard.piecesOf(seat)) {
        final at = pieceCells[id];
        if (at == null) continue;
        byCell.putIfAbsent(at, () => <int>[]).add(id);
      }
    }

    final out = <int, Offset>{};
    for (final entry in byCell.entries) {
      final ids = entry.value;
      if (entry.key == LudoGeometry.homeCell) {
        for (final id in ids) {
          final seat = LudoBoard.seatOf(id);
          final home = _homeDirection(seat);
          final slot = LudoBoard.slotOf(id);
          out[id] = Offset(
            home.dx * cell * 0.62 + home.dy * (slot - 1.5) * cell * 0.34,
            home.dy * cell * 0.62 + home.dx * (slot - 1.5) * cell * 0.34,
          );
        }
        continue;
      }
      if (ids.length == 1) {
        out[ids.first] = Offset.zero;
        continue;
      }
      // Two or more sharing a square: spread them along a short diagonal.
      for (var i = 0; i < ids.length; i++) {
        final spread = (i - (ids.length - 1) / 2) * cell * 0.22;
        out[ids[i]] = Offset(spread, -spread * 0.5);
      }
    }
    return out;
  }

  /// Which way a seat's home column approaches the centre — and therefore which
  /// triangle belongs to it.
  static Offset _homeDirection(LudoSeat seat) => switch (seat) {
        LudoSeat.red => const Offset(-1, 0),
        LudoSeat.green => const Offset(0, -1),
        LudoSeat.yellow => const Offset(1, 0),
        LudoSeat.blue => const Offset(0, 1),
      };

  Widget _ghost(double cell, double pieceSize, int target) {
    final row = LudoGeometry.rowOf(target);
    final col = LudoGeometry.colOf(target);
    return Positioned(
      left: col * cell,
      top: row * cell,
      width: cell,
      height: cell,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onDestinationTap == null
            ? null
            : () {
                Haptics.tap();
                onDestinationTap!();
              },
        child: Center(
          child: TweenAnimationBuilder<double>(
            key: ValueKey(target),
            tween: Tween<double>(begin: 0.5, end: 1),
            duration: Motion.fast,
            curve: Curves.easeOutBack,
            builder: (context, t, _) => Transform.scale(
              scale: t,
              child: SizedBox(
                width: pieceSize,
                height: pieceSize,
                child: CustomPaint(
                  painter: _GhostPainter(color: ludoSeatColor(game.turn)),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _piece({
    required int pieceId,
    required double cell,
    required double pieceSize,
    required double tapSize,
    required Offset offset,
  }) {
    final at = pieceCells[pieceId] ?? 0;
    final row = LudoGeometry.rowOf(at);
    final col = LudoGeometry.colOf(at);
    final seat = LudoBoard.seatOf(pieceId);
    final movable = movablePieces.contains(pieceId);

    // Positioned by the CENTRE of the tap target, so the pawn stays in its square
    // while the touchable box overhangs it.
    final left = col * cell + cell / 2 - tapSize / 2 + offset.dx;
    final top = row * cell + cell / 2 - tapSize / 2 + offset.dy;

    return AnimatedPositioned(
      // Keyed by piece id so identity survives a rebuild: without it Flutter can
      // recycle one seat's pawn into another's position and the animation crosses
      // the board.
      key: ValueKey('ludo-piece-$pieceId'),
      duration: Motion.ludoPieceHop,
      curve: Curves.easeOut,
      left: left,
      top: top,
      width: tapSize,
      height: tapSize,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: movable && onPieceTap != null
            ? () {
                Haptics.tap();
                onPieceTap!(pieceId);
              }
            : null,
        child: Center(
          child: SizedBox(
            width: pieceSize,
            height: pieceSize,
            child: CustomPaint(
              painter: _PiecePainter(
                color: ludoSeatColor(seat),
                selected: selectedPiece == pieceId,
                highlighted: movable,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// The static board: yards, ring, home columns, centre.
class _LudoBoardPainter extends CustomPainter {
  _LudoBoardPainter({required this.seats});

  final List<LudoSeat> seats;

  @override
  void paint(Canvas canvas, Size size) {
    final cell = size.width / LudoGeometry.gridSize;

    Rect rectOf(int flatCell) => Rect.fromLTWH(
          LudoGeometry.colOf(flatCell) * cell,
          LudoGeometry.rowOf(flatCell) * cell,
          cell,
          cell,
        );

    /// The alpha a seat's colour is drawn at. A seat nobody is playing is faded
    /// rather than removed: the board still has to look like a Ludo board.
    double alphaFor(LudoSeat seat) =>
        seats.contains(seat) ? 1.0 : LudoPalette.idleSeatOpacity;

    final gridLine = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.0
      ..color = LudoPalette.pathLine;

    // 1. Yards — solid blocks of colour with white wells, as printed.
    for (final seat in LudoSeat.values) {
      final colour = ludoSeatColor(seat).withValues(alpha: alphaFor(seat));
      final origin = _yardOrigin(seat);
      final rect = Rect.fromLTWH(
        origin.dx * cell,
        origin.dy * cell,
        cell * 6,
        cell * 6,
      );
      final rounded = RRect.fromRectAndRadius(
        rect.deflate(cell * 0.1),
        Radius.circular(cell * 0.55),
      );
      canvas.drawRRect(rounded, Paint()..color = colour);
      // SOLID COLOUR, NO INNER PANEL. An earlier pass laid a cream field inside the
      // quadrant, which rendered as a white card in a coloured frame — the opposite
      // of the bold quadrants a physical board has. The wells alone break up the
      // block.
      canvas.drawRRect(
        rounded,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.5
          ..color = LudoPalette.marking.withValues(alpha: 0.65 * alphaFor(seat)),
      );

      // The four wells a waiting piece parks in.
      for (final slot in LudoGeometry.yardSlots[seat.index]) {
        final centre = rectOf(slot).center;
        canvas.drawCircle(
          centre,
          cell * 0.46,
          Paint()..color = LudoPalette.yardWell.withValues(alpha: alphaFor(seat)),
        );
        canvas.drawCircle(
          centre,
          cell * 0.46,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 1.4
            ..color = LudoPalette.marking.withValues(alpha: 0.5 * alphaFor(seat)),
        );
      }
    }

    // 2. The shared ring — cream squares with an inked grid.
    for (var i = 0; i < LudoGeometry.ringLength; i++) {
      final rect = rectOf(LudoGeometry.ring[i]).deflate(0.5);
      final entrySeat = _seatEnteringAt(i);
      canvas.drawRect(rect, Paint()..color = LudoPalette.path);
      if (entrySeat != null) {
        // A coloured entry square: where that seat's pieces join the ring, and one
        // of the eight squares no capture can happen on.
        canvas.drawRect(
          rect,
          Paint()
            ..color = ludoSeatColor(entrySeat)
                .withValues(alpha: alphaFor(entrySeat)),
        );
      }
      canvas.drawRect(rect, gridLine);

      if (LudoGeometry.safeRingIndices.contains(i) && entrySeat == null) {
        // A star square. Drawn rather than filled so it reads as a marking on the
        // board instead of as somebody's colour.
        _drawStar(
          canvas,
          rect.center,
          cell * 0.30,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 1.5
            ..strokeCap = StrokeCap.round
            ..color = LudoPalette.marking,
        );
      }
    }

    // 3. Home columns — the seat's own colour, full strength, running inwards.
    for (final seat in LudoSeat.values) {
      final colour = ludoSeatColor(seat).withValues(alpha: alphaFor(seat));
      for (final flatCell in LudoGeometry.homeColumns[seat.index]) {
        final rect = rectOf(flatCell).deflate(0.5);
        canvas.drawRect(rect, Paint()..color = LudoPalette.path);
        canvas.drawRect(rect, Paint()..color = colour);
        canvas.drawRect(rect, gridLine);
      }
    }

    _paintCentre(canvas, cell, alphaFor);
  }

  /// The four triangles meeting in the middle — the only part of the board that is
  /// not on the square grid.
  void _paintCentre(
    Canvas canvas,
    double cell,
    double Function(LudoSeat) alphaFor,
  ) {
    final centreRect = Rect.fromLTWH(cell * 6, cell * 6, cell * 3, cell * 3);
    final middle = centreRect.center;

    canvas.drawRect(centreRect, Paint()..color = LudoPalette.path);

    for (final seat in LudoSeat.values) {
      final colour = ludoSeatColor(seat).withValues(alpha: alphaFor(seat));
      final corners = switch (seat) {
        // Each seat's triangle is the one its home column points into.
        LudoSeat.red => [centreRect.topLeft, centreRect.bottomLeft],
        LudoSeat.green => [centreRect.topLeft, centreRect.topRight],
        LudoSeat.yellow => [centreRect.topRight, centreRect.bottomRight],
        LudoSeat.blue => [centreRect.bottomLeft, centreRect.bottomRight],
      };
      final path = Path()
        ..moveTo(middle.dx, middle.dy)
        ..lineTo(corners[0].dx, corners[0].dy)
        ..lineTo(corners[1].dx, corners[1].dy)
        ..close();
      canvas.drawPath(path, Paint()..color = colour);
      canvas.drawPath(
        path,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.2
          ..color = LudoPalette.marking.withValues(alpha: 0.55),
      );
    }

    canvas.drawRect(
      centreRect,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.5
        ..color = LudoPalette.marking,
    );
  }

  static void _drawStar(Canvas canvas, Offset centre, double radius, Paint paint) {
    const points = 5;
    final path = Path();
    for (var i = 0; i < points * 2; i++) {
      final r = i.isEven ? radius : radius * 0.45;
      // Start at the top so the star sits upright, then step half a point at a
      // time between the outer and inner radius.
      final angle = -pi / 2 + i * pi / points;
      final point = Offset(
        centre.dx + r * cos(angle),
        centre.dy + r * sin(angle),
      );
      if (i == 0) {
        path.moveTo(point.dx, point.dy);
      } else {
        path.lineTo(point.dx, point.dy);
      }
    }
    path.close();
    canvas.drawPath(path, paint);
  }

  /// Which seat enters the ring at [ringIndex], if any.
  static LudoSeat? _seatEnteringAt(int ringIndex) {
    for (final seat in LudoSeat.values) {
      if (seat.ringEntry == ringIndex) return seat;
    }
    return null;
  }

  /// Top-left corner of a seat's 6x6 yard, in cells.
  static Offset _yardOrigin(LudoSeat seat) => switch (seat) {
        LudoSeat.red => const Offset(0, 0),
        LudoSeat.green => const Offset(9, 0),
        LudoSeat.yellow => const Offset(9, 9),
        LudoSeat.blue => const Offset(0, 9),
      };

  @override
  bool shouldRepaint(covariant _LudoBoardPainter old) =>
      old.seats.length != seats.length;
}

/// One token: a disc with a dark rim, which is what a physical Ludo piece looks
/// like from above and what stays legible at 17dp.
class _PiecePainter extends CustomPainter {
  _PiecePainter({
    required this.color,
    required this.selected,
    required this.highlighted,
  });

  final Color color;

  /// The piece the player has picked up.
  final bool selected;

  /// A piece this roll could move — worth pointing out, since Ludo's whole
  /// decision is which piece to touch.
  final bool highlighted;

  @override
  void paint(Canvas canvas, Size size) {
    final centre = Offset(size.width / 2, size.height / 2);
    final radius = size.width / 2;

    if (highlighted || selected) {
      canvas.drawCircle(
        centre,
        radius * (selected ? 1.16 : 1.05),
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = selected ? 2.6 : 1.8
          ..color = selected ? LudoPalette.marking : color,
      );
    }

    canvas.drawCircle(centre, radius * 0.86, Paint()..color = color);

    // THE DARK RIM IS AN ACCESSIBILITY REQUIREMENT, NOT A STYLE CHOICE, and it must
    // not be simplified away. A yellow token measures 1.6:1 against the cream path
    // — effectively invisible on its own — and no yellow that passes on cream is
    // still yellow. This outline is what defines the token's shape: 14.8:1 against
    // the path and 9.1:1 against the yellow it encloses. See LudoPalette.seats.
    canvas.drawCircle(
      centre,
      radius * 0.86,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = size.width * 0.09
        ..color = LudoPalette.tokenOutline,
    );

    // A small off-centre highlight reads as a rounded token rather than a dot.
    canvas.drawCircle(
      centre.translate(-radius * 0.22, -radius * 0.26),
      radius * 0.20,
      Paint()..color = LudoPalette.tokenSheen,
    );
  }

  @override
  bool shouldRepaint(covariant _PiecePainter old) =>
      old.color != color ||
      old.selected != selected ||
      old.highlighted != highlighted;
}

/// The outline of where a selected piece would land.
class _GhostPainter extends CustomPainter {
  _GhostPainter({required this.color});

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final centre = Offset(size.width / 2, size.height / 2);
    canvas.drawCircle(
      centre,
      size.width / 2 * 0.86,
      Paint()..color = color.withValues(alpha: 0.35),
    );
    canvas.drawCircle(
      centre,
      size.width / 2 * 0.86,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.2
        // Inked rather than tinted, so the target square is unambiguous even when
        // the moving seat's colour is the pale yellow.
        ..color = LudoPalette.marking,
    );
  }

  @override
  bool shouldRepaint(covariant _GhostPainter old) => old.color != color;
}
