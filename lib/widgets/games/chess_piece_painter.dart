import 'package:flutter/material.dart';

import '../../models/games/chess_piece.dart';
import '../../theme/games_theme.dart';

/// Renders a crisp vector chess piece with arcade-styled inking and high contrast.
class ChessPieceWidget extends StatelessWidget {
  const ChessPieceWidget({
    super.key,
    required this.piece,
    this.size = 40,
  });

  final ChessPiece piece;
  final double size;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: size,
      height: size,
      child: CustomPaint(
        painter: _ChessPiecePainter(piece: piece),
      ),
    );
  }
}

class _ChessPiecePainter extends CustomPainter {
  const _ChessPiecePainter({required this.piece});

  final ChessPiece piece;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final isWhite = piece.color == PieceColor.white;

    final fillPaint = Paint()
      ..color = isWhite ? ChessPalette.pieceWhite : ChessPalette.pieceBlack
      ..style = PaintingStyle.fill;

    final strokePaint = Paint()
      ..color = isWhite ? ChessPalette.pieceWhiteOutline : ChessPalette.pieceWhiteOutline
      ..style = PaintingStyle.stroke
      ..strokeWidth = w * 0.045
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;

    final detailPaint = Paint()
      ..color = isWhite ? ChessPalette.pieceWhiteOutline : const Color(0xFFD4C8B8)
      ..style = PaintingStyle.stroke
      ..strokeWidth = w * 0.035
      ..strokeCap = StrokeCap.round;

    // Draw piece specific paths
    switch (piece.type) {
      case PieceType.pawn:
        _drawPawn(canvas, w, h, fillPaint, strokePaint, detailPaint, isWhite);
      case PieceType.knight:
        _drawKnight(canvas, w, h, fillPaint, strokePaint, detailPaint, isWhite);
      case PieceType.bishop:
        _drawBishop(canvas, w, h, fillPaint, strokePaint, detailPaint, isWhite);
      case PieceType.rook:
        _drawRook(canvas, w, h, fillPaint, strokePaint, detailPaint, isWhite);
      case PieceType.queen:
        _drawQueen(canvas, w, h, fillPaint, strokePaint, detailPaint, isWhite);
      case PieceType.king:
        _drawKing(canvas, w, h, fillPaint, strokePaint, detailPaint, isWhite);
    }
  }

  void _drawBase(Canvas canvas, double w, double h, Paint fill, Paint stroke) {
    final path = Path()
      ..moveTo(w * 0.20, h * 0.88)
      ..quadraticBezierTo(w * 0.50, h * 0.82, w * 0.80, h * 0.88)
      ..lineTo(w * 0.84, h * 0.94)
      ..lineTo(w * 0.16, h * 0.94)
      ..close();
    canvas.drawPath(path, fill);
    canvas.drawPath(path, stroke);
  }

  void _drawPawn(Canvas canvas, double w, double h, Paint fill, Paint stroke, Paint detail, bool isWhite) {
    _drawBase(canvas, w, h, fill, stroke);

    // Body
    final body = Path()
      ..moveTo(w * 0.32, h * 0.84)
      ..cubicTo(w * 0.38, h * 0.60, w * 0.40, h * 0.52, w * 0.38, h * 0.44)
      ..lineTo(w * 0.62, h * 0.44)
      ..cubicTo(w * 0.60, h * 0.52, w * 0.62, h * 0.60, w * 0.68, h * 0.84)
      ..close();
    canvas.drawPath(body, fill);
    canvas.drawPath(body, stroke);

    // Head
    canvas.drawCircle(Offset(w * 0.50, h * 0.30), w * 0.16, fill);
    canvas.drawCircle(Offset(w * 0.50, h * 0.30), w * 0.16, stroke);

    // Collar ring
    canvas.drawLine(Offset(w * 0.34, h * 0.44), Offset(w * 0.66, h * 0.44), stroke);
  }

  void _drawKnight(Canvas canvas, double w, double h, Paint fill, Paint stroke, Paint detail, bool isWhite) {
    _drawBase(canvas, w, h, fill, stroke);

    final path = Path()
      ..moveTo(w * 0.24, h * 0.86)
      ..cubicTo(w * 0.24, h * 0.70, w * 0.20, h * 0.56, w * 0.28, h * 0.40)
      ..cubicTo(w * 0.28, h * 0.32, w * 0.36, h * 0.24, w * 0.44, h * 0.22) // Ear top
      ..lineTo(w * 0.48, h * 0.30)
      ..cubicTo(w * 0.58, h * 0.32, w * 0.68, h * 0.38, w * 0.74, h * 0.48) // Snout
      ..lineTo(w * 0.64, h * 0.56)
      ..cubicTo(w * 0.56, h * 0.52, w * 0.50, h * 0.54, w * 0.46, h * 0.60) // Jaw
      ..cubicTo(w * 0.48, h * 0.72, w * 0.62, h * 0.78, w * 0.76, h * 0.86) // Chest
      ..close();

    canvas.drawPath(path, fill);
    canvas.drawPath(path, stroke);

    // Eye dot and mane groove
    canvas.drawCircle(
      Offset(w * 0.42, h * 0.40),
      w * 0.035,
      Paint()..color = isWhite ? stroke.color : detail.color,
    );
    canvas.drawLine(Offset(w * 0.30, h * 0.52), Offset(w * 0.36, h * 0.58), detail);
  }

  void _drawBishop(Canvas canvas, double w, double h, Paint fill, Paint stroke, Paint detail, bool isWhite) {
    _drawBase(canvas, w, h, fill, stroke);

    // Body & Mitre
    final path = Path()
      ..moveTo(w * 0.30, h * 0.86)
      ..cubicTo(w * 0.34, h * 0.64, w * 0.28, h * 0.46, w * 0.40, h * 0.24)
      ..lineTo(w * 0.50, h * 0.18)
      ..lineTo(w * 0.60, h * 0.24)
      ..cubicTo(w * 0.72, h * 0.46, w * 0.66, h * 0.64, w * 0.70, h * 0.86)
      ..close();
    canvas.drawPath(path, fill);
    canvas.drawPath(path, stroke);

    // Mitre top pommel
    canvas.drawCircle(Offset(w * 0.50, h * 0.16), w * 0.05, fill);
    canvas.drawCircle(Offset(w * 0.50, h * 0.16), w * 0.05, stroke);

    // Cleft / Slit
    canvas.drawLine(Offset(w * 0.44, h * 0.32), Offset(w * 0.56, h * 0.42), detail);
    canvas.drawLine(Offset(w * 0.34, h * 0.72), Offset(w * 0.66, h * 0.72), detail);
  }

  void _drawRook(Canvas canvas, double w, double h, Paint fill, Paint stroke, Paint detail, bool isWhite) {
    _drawBase(canvas, w, h, fill, stroke);

    // Tower & Battlements
    final path = Path()
      ..moveTo(w * 0.28, h * 0.86)
      ..lineTo(w * 0.32, h * 0.42)
      ..lineTo(w * 0.24, h * 0.42)
      ..lineTo(w * 0.24, h * 0.24)
      ..lineTo(w * 0.34, h * 0.24)
      ..lineTo(w * 0.34, h * 0.32)
      ..lineTo(w * 0.44, h * 0.32)
      ..lineTo(w * 0.44, h * 0.24)
      ..lineTo(w * 0.56, h * 0.24)
      ..lineTo(w * 0.56, h * 0.32)
      ..lineTo(w * 0.66, h * 0.32)
      ..lineTo(w * 0.66, h * 0.24)
      ..lineTo(w * 0.76, h * 0.24)
      ..lineTo(w * 0.76, h * 0.42)
      ..lineTo(w * 0.68, h * 0.42)
      ..lineTo(w * 0.72, h * 0.86)
      ..close();

    canvas.drawPath(path, fill);
    canvas.drawPath(path, stroke);

    // Battlement rim line
    canvas.drawLine(Offset(w * 0.26, h * 0.42), Offset(w * 0.74, h * 0.42), stroke);
  }

  void _drawQueen(Canvas canvas, double w, double h, Paint fill, Paint stroke, Paint detail, bool isWhite) {
    _drawBase(canvas, w, h, fill, stroke);

    // Crown flare with 5 points
    final crown = Path()
      ..moveTo(w * 0.30, h * 0.86)
      ..lineTo(w * 0.34, h * 0.58)
      ..lineTo(w * 0.20, h * 0.32) // Left outer point
      ..lineTo(w * 0.34, h * 0.44)
      ..lineTo(w * 0.38, h * 0.28) // Left inner point
      ..lineTo(w * 0.46, h * 0.42)
      ..lineTo(w * 0.50, h * 0.24) // Center tall point
      ..lineTo(w * 0.54, h * 0.42)
      ..lineTo(w * 0.62, h * 0.28) // Right inner point
      ..lineTo(w * 0.66, h * 0.44)
      ..lineTo(w * 0.80, h * 0.32) // Right outer point
      ..lineTo(w * 0.66, h * 0.58)
      ..lineTo(w * 0.70, h * 0.86)
      ..close();

    canvas.drawPath(crown, fill);
    canvas.drawPath(crown, stroke);

    // Pearls on 5 coronet tips
    for (final pt in [
      Offset(w * 0.20, h * 0.32),
      Offset(w * 0.38, h * 0.28),
      Offset(w * 0.50, h * 0.24),
      Offset(w * 0.62, h * 0.28),
      Offset(w * 0.80, h * 0.32),
    ]) {
      canvas.drawCircle(pt, w * 0.04, fill);
      canvas.drawCircle(pt, w * 0.04, stroke);
    }

    // Waist band
    canvas.drawLine(Offset(w * 0.32, h * 0.60), Offset(w * 0.68, h * 0.60), stroke);
  }

  void _drawKing(Canvas canvas, double w, double h, Paint fill, Paint stroke, Paint detail, bool isWhite) {
    _drawBase(canvas, w, h, fill, stroke);

    // Royal robe and crown dome
    final path = Path()
      ..moveTo(w * 0.28, h * 0.86)
      ..cubicTo(w * 0.32, h * 0.66, w * 0.24, h * 0.52, w * 0.28, h * 0.36)
      ..cubicTo(w * 0.34, h * 0.30, w * 0.42, h * 0.28, w * 0.50, h * 0.28)
      ..cubicTo(w * 0.58, h * 0.28, w * 0.66, h * 0.30, w * 0.72, h * 0.36)
      ..cubicTo(w * 0.76, h * 0.52, w * 0.68, h * 0.66, w * 0.72, h * 0.86)
      ..close();

    canvas.drawPath(path, fill);
    canvas.drawPath(path, stroke);

    // Crown cross on top
    final crossY = h * 0.20;
    final crossX = w * 0.50;
    final crossArm = w * 0.07;
    // Vertical post
    canvas.drawLine(Offset(crossX, crossY - crossArm), Offset(crossX, crossY + crossArm), stroke);
    // Horizontal crossbar
    canvas.drawLine(Offset(crossX - crossArm, crossY - crossArm * 0.3),
        Offset(crossX + crossArm, crossY - crossArm * 0.3), stroke);

    // Waist band
    canvas.drawLine(Offset(w * 0.32, h * 0.62), Offset(w * 0.68, h * 0.62), stroke);
  }

  @override
  bool shouldRepaint(covariant _ChessPiecePainter old) => old.piece != piece;
}
