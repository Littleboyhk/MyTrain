import 'package:flutter/material.dart';

/// Vector rendering of the My Train app icon inside a crisp circular badge:
/// violet-to-indigo gradient disk carrying the arched white express cab, wide
/// panoramic windshield, twin pill headlights, and two horizontal track bars.
class MyTrainLogoMark extends StatelessWidget {
  const MyTrainLogoMark({
    super.key,
    this.size = 32,
    this.showRim = true,
    this.showGlow = true,
  });

  final double size;
  final bool showRim;
  final bool showGlow;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: size,
      height: size,
      child: CustomPaint(
        painter: _MyTrainLogoPainter(showRim: showRim, showGlow: showGlow),
      ),
    );
  }
}

class _MyTrainLogoPainter extends CustomPainter {
  const _MyTrainLogoPainter({
    required this.showRim,
    required this.showGlow,
  });

  final bool showRim;
  final bool showGlow;

  static const _gradStart = Color(0xFF9368FF);
  static const _gradMid = Color(0xFF7963FA);
  static const _gradEnd = Color(0xFF6366F1);
  static const _cutoutTint = Color(0xFF6B5DF4);

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final side = w < h ? w : h;
    final center = Offset(w / 2, h / 2);
    final radius = side / 2;
    final circleRect = Rect.fromCircle(center: center, radius: radius);

    if (showGlow) {
      final glowPaint = Paint()
        ..color = const Color(0xFF8B5CF6).withValues(alpha: 0.52)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 5);
      canvas.drawCircle(center, radius, glowPaint);
    }

    final bgPaint = Paint()
      ..shader = const LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [_gradStart, _gradMid, _gradEnd],
      ).createShader(circleRect);
    canvas.drawCircle(center, radius, bgPaint);

    if (showRim) {
      final stroke = (side * 0.055).clamp(1.3, 2.0);
      final rimPaint = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = stroke
        ..color = Colors.white.withValues(alpha: 0.88);
      canvas.drawCircle(center, radius - stroke / 2, rimPaint);
    }

    final white = Paint()..color = Colors.white;
    final cutout = Paint()..color = _cutoutTint;
    final cx = center.dx;
    final top = (h - side) / 2;

    // Smooth dome-arched train body centered cleanly within the circle.
    final cabRect = Rect.fromCenter(
      center: Offset(cx, top + side * 0.445),
      width: side * 0.37,
      height: side * 0.46,
    );
    final cabShape = RRect.fromRectAndCorners(
      cabRect,
      topLeft: Radius.circular(side * 0.185),
      topRight: Radius.circular(side * 0.185),
      bottomLeft: Radius.circular(side * 0.06),
      bottomRight: Radius.circular(side * 0.06),
    );
    canvas.drawRRect(cabShape, white);

    // Panoramic rounded windshield cutout.
    final windowRect = RRect.fromRectAndRadius(
      Rect.fromCenter(
        center: Offset(cx, top + side * 0.38),
        width: side * 0.255,
        height: side * 0.135,
      ),
      Radius.circular(side * 0.042),
    );
    canvas.drawRRect(windowRect, cutout);

    // Twin pill headlights.
    for (final sign in const [-1.0, 1.0]) {
      final lightRect = RRect.fromRectAndRadius(
        Rect.fromCenter(
          center: Offset(cx + sign * side * 0.10, top + side * 0.545),
          width: side * 0.088,
          height: side * 0.044,
        ),
        Radius.circular(side * 0.022),
      );
      canvas.drawRRect(lightRect, cutout);
    }

    // Two horizontal track bars beneath the cab.
    final upperBar = RRect.fromRectAndRadius(
      Rect.fromCenter(
        center: Offset(cx, top + side * 0.735),
        width: side * 0.32,
        height: side * 0.044,
      ),
      Radius.circular(side * 0.022),
    );
    canvas.drawRRect(upperBar, white);

    final lowerBar = RRect.fromRectAndRadius(
      Rect.fromCenter(
        center: Offset(cx, top + side * 0.808),
        width: side * 0.24,
        height: side * 0.042,
      ),
      Radius.circular(side * 0.021),
    );
    canvas.drawRRect(lowerBar, white);
  }

  @override
  bool shouldRepaint(covariant _MyTrainLogoPainter oldDelegate) =>
      oldDelegate.showRim != showRim || oldDelegate.showGlow != showGlow;
}
