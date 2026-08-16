import 'package:flutter/material.dart';

import '../../models/games/chess_board.dart';
import '../../models/games/chess_move.dart';
import '../../models/games/chess_piece.dart';
import '../../theme/games_theme.dart';
import '../../theme/motion.dart';
import '../../utils/haptics.dart';
import 'chess_piece_painter.dart';

class ChessBoardView extends StatelessWidget {
  const ChessBoardView({
    super.key,
    required this.board,
    this.perspective = PieceColor.white,
    this.selectedSquare,
    this.legalMovesFromSelected = const [],
    this.lastMove,
    this.checkedKingSquare,
    required this.onSquareTap,
    this.isInteractive = true,
  });

  final ChessBoard board;
  final PieceColor perspective;
  final int? selectedSquare;
  final List<ChessMove> legalMovesFromSelected;
  final ChessMove? lastMove;
  final int? checkedKingSquare;
  final ValueChanged<int> onSquareTap;
  final bool isInteractive;

  /// Converts a board square index (0..63) to UI (row, col) given perspective.
  (int, int) _toUiCoords(int sq) {
    if (perspective == PieceColor.white) {
      return (sq ~/ 8, sq % 8);
    } else {
      final flipped = 63 - sq;
      return (flipped ~/ 8, flipped % 8);
    }
  }

  /// Converts UI (row, col) to board square index (0..63).
  int _toSquare(int uiRow, int uiCol) {
    if (perspective == PieceColor.white) {
      return uiRow * 8 + uiCol;
    } else {
      return 63 - (uiRow * 8 + uiCol);
    }
  }

  @override
  Widget build(BuildContext context) {
    return AspectRatio(
      aspectRatio: 1.0,
      child: LayoutBuilder(
        builder: (context, constraints) {
          final boardSize = constraints.maxWidth;
          final squareSize = boardSize / 8.0;

          // Collect pieces currently on board
          final pieces = <_PlacedPiece>[];
          for (var sq = 0; sq < 64; sq++) {
            final piece = board.pieceAt(sq);
            if (piece != null) {
              final (r, c) = _toUiCoords(sq);
              pieces.add(_PlacedPiece(
                square: sq,
                piece: piece,
                uiRow: r,
                uiCol: c,
              ));
            }
          }

          final targetSquares = legalMovesFromSelected.map((m) => m.to).toSet();

          return Container(
            decoration: BoxDecoration(
              color: ChessPalette.boardDark,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: ChessPalette.boardBorder, width: 3),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.18),
                  blurRadius: 16,
                  offset: const Offset(0, 6),
                ),
              ],
            ),
            clipBehavior: Clip.antiAlias,
            child: Stack(
              children: [
                // 1. Static 8x8 squares + coordinates
                Positioned.fill(
                  child: CustomPaint(
                    painter: _BoardGridPainter(
                      perspective: perspective,
                      selectedSquare: selectedSquare,
                      lastMove: lastMove,
                      checkedKingSquare: checkedKingSquare,
                    ),
                  ),
                ),

                // 2. Legal move indicator dots & capture rings
                for (final targetSq in targetSquares) ...[
                  Builder(builder: (context) {
                    final (r, c) = _toUiCoords(targetSq);
                    final isCapture = board.squares[targetSq] != 0 ||
                        (legalMovesFromSelected
                            .any((m) => m.to == targetSq && m.isEnPassant));
                    return Positioned(
                      left: c * squareSize,
                      top: r * squareSize,
                      width: squareSize,
                      height: squareSize,
                      child: IgnorePointer(
                        child: Center(
                          child: isCapture
                              ? Container(
                                  width: squareSize * 0.78,
                                  height: squareSize * 0.78,
                                  decoration: BoxDecoration(
                                    shape: BoxShape.circle,
                                    border: Border.all(
                                      color: ChessPalette.squareCapture,
                                      width: 3.5,
                                    ),
                                  ),
                                )
                              : Container(
                                  width: squareSize * 0.28,
                                  height: squareSize * 0.28,
                                  decoration: BoxDecoration(
                                    color: ChessPalette.squareLegalDot
                                        .withValues(alpha: 0.65),
                                    shape: BoxShape.circle,
                                  ),
                                ),
                        ),
                      ),
                    );
                  }),
                ],

                // 3. Pieces with AnimatedPositioned
                for (final p in pieces) ...[
                  AnimatedPositioned(
                    key: ValueKey('piece_${p.square}_${p.piece.code}'),
                    duration: Motion.fast,
                    curve: Motion.standard,
                    left: p.uiCol * squareSize,
                    top: p.uiRow * squareSize,
                    width: squareSize,
                    height: squareSize,
                    child: IgnorePointer(
                      child: Center(
                        child: ChessPieceWidget(
                          piece: p.piece,
                          size: squareSize * 0.86,
                        ),
                      ),
                    ),
                  ),
                ],

                // 4. Interactive touch grid
                if (isInteractive) ...[
                  Positioned.fill(
                    child: Column(
                      children: List.generate(8, (r) {
                        return Expanded(
                          child: Row(
                            children: List.generate(8, (c) {
                              final sq = _toSquare(r, c);
                              return Expanded(
                                child: GestureDetector(
                                  behavior: HitTestBehavior.opaque,
                                  onTap: () {
                                    Haptics.selection();
                                    onSquareTap(sq);
                                  },
                                ),
                              );
                            }),
                          ),
                        );
                      }),
                    ),
                  ),
                ],
              ],
            ),
          );
        },
      ),
    );
  }
}

class _PlacedPiece {
  final int square;
  final ChessPiece piece;
  final int uiRow;
  final int uiCol;

  const _PlacedPiece({
    required this.square,
    required this.piece,
    required this.uiRow,
    required this.uiCol,
  });
}

class _BoardGridPainter extends CustomPainter {
  const _BoardGridPainter({
    required this.perspective,
    this.selectedSquare,
    this.lastMove,
    this.checkedKingSquare,
  });

  final PieceColor perspective;
  final int? selectedSquare;
  final ChessMove? lastMove;
  final int? checkedKingSquare;

  @override
  void paint(Canvas canvas, Size size) {
    final sqW = size.width / 8.0;
    final sqH = size.height / 8.0;

    final lightPaint = Paint()..color = ChessPalette.boardLight;
    final darkPaint = Paint()..color = ChessPalette.boardDark;
    final selectedPaint = Paint()..color = ChessPalette.squareSelected;
    final previousPaint = Paint()..color = ChessPalette.squarePrevious;
    final checkPaint = Paint()..color = ChessPalette.squareCheck.withValues(alpha: 0.45);

    final isWhiteView = perspective == PieceColor.white;

    for (var r = 0; r < 8; r++) {
      for (var c = 0; c < 8; c++) {
        final sq = isWhiteView ? (r * 8 + c) : (63 - (r * 8 + c));
        final isLight = (r + c) % 2 == 0;
        final rect = Rect.fromLTWH(c * sqW, r * sqH, sqW, sqH);

        // Base square
        canvas.drawRect(rect, isLight ? lightPaint : darkPaint);

        // Last move highlight
        if (lastMove != null && (sq == lastMove!.from || sq == lastMove!.to)) {
          canvas.drawRect(rect, previousPaint);
        }

        // Selected square highlight
        if (selectedSquare == sq) {
          canvas.drawRect(rect, selectedPaint);
        }

        // Checked king highlight
        if (checkedKingSquare == sq) {
          canvas.drawRect(rect, checkPaint);
        }

        // Coordinate labels along edges
        // File letter at bottom row
        if (r == 7) {
          final fileChar = String.fromCharCode('a'.codeUnitAt(0) + (isWhiteView ? c : (7 - c)));
          final textPainter = TextPainter(
            text: TextSpan(
              text: fileChar,
              style: TextStyle(
                fontSize: 10,
                fontWeight: FontWeight.w800,
                color: isLight ? ChessPalette.boardDark : ChessPalette.boardLight,
              ),
            ),
            textDirection: TextDirection.ltr,
          )..layout();
          textPainter.paint(canvas, Offset(c * sqW + sqW - textPainter.width - 3, r * sqH + sqH - textPainter.height - 2));
        }

        // Rank number at left column
        if (c == 0) {
          final rankChar = '${isWhiteView ? (8 - r) : (r + 1)}';
          final textPainter = TextPainter(
            text: TextSpan(
              text: rankChar,
              style: TextStyle(
                fontSize: 10,
                fontWeight: FontWeight.w800,
                color: isLight ? ChessPalette.boardDark : ChessPalette.boardLight,
              ),
            ),
            textDirection: TextDirection.ltr,
          )..layout();
          textPainter.paint(canvas, Offset(c * sqW + 3, r * sqH + 2));
        }
      }
    }
  }

  @override
  bool shouldRepaint(covariant _BoardGridPainter old) =>
      old.perspective != perspective ||
      old.selectedSquare != selectedSquare ||
      old.lastMove != lastMove ||
      old.checkedKingSquare != checkedKingSquare;
}
