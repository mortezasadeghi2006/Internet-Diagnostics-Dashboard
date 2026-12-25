import 'dart:math';
import 'package:flutter/material.dart';

class LiquidSpeedometer extends StatelessWidget {
  final double speed;
  final double wavePhase;
  final bool isUpload;

  const LiquidSpeedometer({
    super.key,
    required this.speed,
    required this.wavePhase,
    required this.isUpload,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        SizedBox(
          width: 280,
          height: 165,
          child: CustomPaint(
            painter: LiquidGaugePainter(
              speed: speed,
              wavePhase: wavePhase,
              isUpload: isUpload,
            ),
          ),
        ),
        const SizedBox(height: 6),
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          crossAxisAlignment: CrossAxisAlignment.baseline,
          textBaseline: TextBaseline.alphabetic,
          children: [
            Text(
              speed.toStringAsFixed(1),
              style: TextStyle(
                fontSize: 34,
                fontWeight: FontWeight.w900,
                color: isUpload ? const Color(0xFFFF416C) : const Color(0xFF00F2FE),
                shadows: [
                  Shadow(
                    color: (isUpload
                            ? const Color(0xFFFF416C)
                            : const Color(0xFF00F2FE))
                        .withOpacity(0.5),
                    blurRadius: 12,
                  ),
                ],
              ),
            ),
            const SizedBox(width: 6),
            const Text(
              'Mbps',
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.bold,
                color: Colors.white70,
              ),
            ),
          ],
        ),
      ],
    );
  }
}

class LiquidGaugePainter extends CustomPainter {
  final double speed;
  final double wavePhase;
  final bool isUpload;

  LiquidGaugePainter({
    required this.speed,
    required this.wavePhase,
    required this.isUpload,
  });

  static const double maxSpeed = 100.0;

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height - 15);
    final radius = size.height - 25;
    final rect = Rect.fromCircle(center: center, radius: radius);

    // 1. کمان پس زمینه تیره و سه بعدی
    final bgPaint = Paint()
      ..color = const Color(0xFF162032)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 22
      ..strokeCap = StrokeCap.round;
    canvas.drawArc(rect, pi, pi, false, bgPaint);

    // 2. خطوط مدرج روی کمان (Ticks)
    final tickPaint = Paint()
      ..color = Colors.white24
      ..strokeWidth = 2;

    for (var i = 0; i <= 10; i++) {
      final angle = pi + (pi * i / 10);
      final p1 = center + Offset(cos(angle), sin(angle)) * (radius - 16);
      final p2 = center + Offset(cos(angle), sin(angle)) * (radius + 14);
      canvas.drawLine(p1, p2, tickPaint);
    }

    // 3. محاسبه نسبت پر شدن میله مایع
    final fillRatio = (speed / maxSpeed).clamp(0.0, 1.0);
    final sweepAngle = pi * fillRatio;

    if (fillRatio > 0.01) {
      // تعریف رنگ‌های مایع بر اساس حالت (دانلود: فیروزه‌ای/بنفش، آپلود: نارنجی/قرمز)
      final liquidColors = isUpload
          ? [
              const Color(0xFFFF416C),
              const Color(0xFFFF4B2B),
              const Color(0xFFFFB703)
            ]
          : [
              const Color(0xFF00F2FE),
              const Color(0xFF4FACFE),
              const Color(0xFF7F00FF)
            ];

      final liquidGradient = SweepGradient(
        center: Alignment.center,
        startAngle: pi,
        endAngle: 2 * pi,
        colors: liquidColors,
      );

      final liquidPaint = Paint()
        ..shader = liquidGradient.createShader(rect)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 20
        ..strokeCap = StrokeCap.round;

      // کشیدن کمان مایع رنگی
      canvas.drawArc(rect, pi, sweepAngle, false, liquidPaint);

      // 4. افکت موج مایع در بالای میله (Liquid Wave Effect)
      final waveRadius = radius;
      final tipAngle = pi + sweepAngle;
      final waveCenter = center + Offset(cos(tipAngle), sin(tipAngle)) * waveRadius;

      final waveGlow = Paint()
        ..color = liquidColors.first.withOpacity(0.8)
        ..style = PaintingStyle.fill
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 8);

      final waveOffset = sin(wavePhase) * 4.0;
      canvas.drawCircle(
        waveCenter + Offset(0, waveOffset),
        12,
        waveGlow,
      );
    }

    // 5. عقربه سه بعدی متحرک
    final needleAngle = pi + sweepAngle;
    final needleTip = center + Offset(cos(needleAngle), sin(needleAngle)) * (radius - 10);

    final needlePaint = Paint()
      ..color = isUpload ? const Color(0xFFFF416C) : const Color(0xFF00F2FE)
      ..strokeWidth = 4
      ..strokeCap = StrokeCap.round;

    final glowPaint = Paint()
      ..color = (isUpload ? const Color(0xFFFF416C) : const Color(0xFF00F2FE))
          .withOpacity(0.6)
      ..strokeWidth = 8
      ..strokeCap = StrokeCap.round
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 6);

    // سایه درخشان عقربه
    canvas.drawLine(center, needleTip, glowPaint);
    // خط اصلی عقربه
    canvas.drawLine(center, needleTip, needlePaint);

    // مرکز عقربه سه بعدی
    final centerCapBg = Paint()..color = const Color(0xFF0B0F19);
    final centerCapRing = Paint()
      ..color = isUpload ? const Color(0xFFFF416C) : const Color(0xFF00F2FE)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3;

    canvas.drawCircle(center, 12, centerCapBg);
    canvas.drawCircle(center, 12, centerCapRing);
    canvas.drawCircle(
      center,
      5,
      Paint()
        ..color = isUpload ? const Color(0xFFFF416C) : const Color(0xFF00F2FE),
    );
  }

  @override
  bool shouldRepaint(LiquidGaugePainter old) =>
      old.speed != speed || old.wavePhase != wavePhase || old.isUpload != isUpload;
}
