import 'dart:math';

import 'package:flutter/material.dart';

import '../constants.dart';
import '../models/speed_model.dart';

/// نمودار زنده سرعت با منحنی نرم، خطوط شبکه، برچسب بیشینه و نقطه پایانی.
/// محور افقی بر اساس زمان واقعی نقطه‌هاست، نه شماره آن‌ها؛ پس حذف نقطه‌های
/// قدیمی محور را جابه‌جا نمی‌کند.
class SpeedChartPainter extends CustomPainter {
  final List<SpeedPoint> points;
  final bool isUpload;

  const SpeedChartPainter({required this.points, required this.isUpload});

  @override
  void paint(Canvas canvas, Size size) {
    if (points.isEmpty) return;
    final mainColor = isUpload ? kPink : kCyan;
    const leftPad = 34.0;
    const bottomPad = 4.0;
    final chartW = size.width - leftPad;
    final chartH = size.height - bottomPad;

    final maxVal = max(points.map((p) => p.mbps).reduce(max), 10.0);
    final niceMax = _niceCeil(maxVal);
    final t0 = points.first.timeSec;
    final t1 = max(points.last.timeSec, t0 + 1);

    Offset toOffset(SpeedPoint p) {
      final x = leftPad + ((p.timeSec - t0) / (t1 - t0)) * chartW;
      final y = chartH - (p.mbps / niceMax).clamp(0.0, 1.0) * (chartH - 8);
      return Offset(x, y);
    }

    // خطوط شبکه و برچسب محور عمودی
    final gridPaint = Paint()
      ..color = Colors.white.withValues(alpha: 0.07)
      ..strokeWidth = 1;
    for (var i = 0; i <= 4; i++) {
      final value = niceMax * i / 4;
      final y = chartH - (value / niceMax) * (chartH - 8);
      canvas.drawLine(Offset(leftPad, y), Offset(size.width, y), gridPaint);
      final tp = TextPainter(
        text: TextSpan(
          text: value.toStringAsFixed(value >= 100 ? 0 : 0),
          style: const TextStyle(color: Colors.white38, fontSize: 9),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      tp.paint(canvas, Offset(leftPad - tp.width - 5, y - tp.height / 2));
    }

    // منحنی نرم با منحنی‌های درجه‌دو بین نقطه‌ها
    final offsets = points.map(toOffset).toList();
    final path = Path()..moveTo(offsets.first.dx, offsets.first.dy);
    for (var i = 1; i < offsets.length; i++) {
      final prev = offsets[i - 1];
      final curr = offsets[i];
      final mid = Offset((prev.dx + curr.dx) / 2, (prev.dy + curr.dy) / 2);
      path.quadraticBezierTo(prev.dx, prev.dy, mid.dx, mid.dy);
    }
    path.lineTo(offsets.last.dx, offsets.last.dy);

    final fillPath = Path.from(path)
      ..lineTo(offsets.last.dx, chartH)
      ..lineTo(offsets.first.dx, chartH)
      ..close();
    final fillPaint = Paint()
      ..shader = LinearGradient(
        colors: [
          mainColor.withValues(alpha: 0.35),
          mainColor.withValues(alpha: 0.0),
        ],
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
      ).createShader(Rect.fromLTWH(0, 0, size.width, size.height))
      ..style = PaintingStyle.fill;
    canvas.drawPath(fillPath, fillPaint);

    final glowPaint = Paint()
      ..color = mainColor.withValues(alpha: 0.5)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 6
      ..strokeCap = StrokeCap.round
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 4);
    final linePaint = Paint()
      ..color = mainColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.5
      ..strokeCap = StrokeCap.round;
    canvas.drawPath(path, glowPaint);
    canvas.drawPath(path, linePaint);

    // نقطه پایانی با برچسب مقدار فعلی
    final last = offsets.last;
    canvas.drawCircle(
      last,
      7,
      Paint()..color = mainColor.withValues(alpha: 0.35),
    );
    canvas.drawCircle(last, 3.5, Paint()..color = mainColor);
    final label = TextPainter(
      text: TextSpan(
        text: points.last.mbps.toStringAsFixed(1),
        style: TextStyle(
          color: mainColor,
          fontSize: 10,
          fontWeight: FontWeight.bold,
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    final labelX = min(last.dx - label.width / 2, size.width - label.width);
    label.paint(canvas, Offset(max(labelX, leftPad), max(last.dy - 18, 0)));
  }

  double _niceCeil(double value) {
    const steps = [10.0, 25.0, 50.0, 100.0, 250.0, 500.0, 1000.0, 2500.0];
    for (final step in steps) {
      if (value <= step) return step;
    }
    return value;
  }

  @override
  bool shouldRepaint(SpeedChartPainter old) {
    if (old.isUpload != isUpload) return true;
    if (old.points.length != points.length) return true;
    if (points.isEmpty) return false;
    return old.points.last != points.last;
  }
}
