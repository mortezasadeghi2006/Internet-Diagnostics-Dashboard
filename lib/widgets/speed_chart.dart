import 'dart:math';
import 'package:flutter/material.dart';
import '../models/speed_model.dart';

class SpeedChartPainter extends CustomPainter {
  final List<SpeedPoint> points;
  final bool isUpload;

  SpeedChartPainter({required this.points, required this.isUpload});

  @override
  void paint(Canvas canvas, Size size) {
    if (points.isEmpty) return;

    final maxVal = points.map((p) => p.mbps).reduce(max).clamp(10.0, 300.0);
    final path = Path();
    final fillPath = Path();

    final mainColor =
        isUpload ? const Color(0xFFFF416C) : const Color(0xFF00F2FE);

    final stepX = size.width / (points.length > 1 ? points.length - 1 : 1);

    for (var i = 0; i < points.length; i++) {
      final x = i * stepX;
      final normalizedY = (points[i].mbps / maxVal).clamp(0.0, 1.0);
      final y = size.height - (normalizedY * (size.height - 10));

      if (i == 0) {
        path.moveTo(x, y);
        fillPath.moveTo(x, size.height);
        fillPath.lineTo(x, y);
      } else {
        path.lineTo(x, y);
        fillPath.lineTo(x, y);
      }
    }

    fillPath.lineTo(size.width, size.height);
    fillPath.close();

    // گرادیان زیر نمودار
    final fillGradient = LinearGradient(
      colors: [
        mainColor.withOpacity(0.35),
        mainColor.withOpacity(0.0),
      ],
      begin: Alignment.topCenter,
      end: Alignment.bottomCenter,
    );

    final fillPaint = Paint()
      ..shader = fillGradient.createShader(Rect.fromLTWH(0, 0, size.width, size.height))
      ..style = PaintingStyle.fill;

    canvas.drawPath(fillPath, fillPaint);

    // خط اصلی نمودار (درخشان)
    final linePaint = Paint()
      ..color = mainColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.5
      ..strokeCap = StrokeCap.round;

    final glowLinePaint = Paint()
      ..color = mainColor.withOpacity(0.5)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 6
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 4);

    canvas.drawPath(path, glowLinePaint);
    canvas.drawPath(path, linePaint);
  }

  @override
  bool shouldRepaint(SpeedChartPainter old) => true;
}
