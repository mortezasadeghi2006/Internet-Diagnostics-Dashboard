import 'dart:math';

import 'package:flutter/material.dart';

import '../constants.dart';
import '../core/speed_math.dart';

/// سرعت‌سنج مایع با مقیاس لگاریتمی تا ۱۰۰۰ مگابیت (نسخه قبلی روی ۱۰۰
/// اشباع می‌شد)، حرکت نرم عقربه و نبض هنگام تست.
/// بازنقاشی فقط داخل همین ویجت اتفاق می‌افتد، نه کل صفحه.
class LiquidSpeedometer extends StatefulWidget {
  final double speed;
  final bool isUpload;
  final bool isTesting;

  const LiquidSpeedometer({
    super.key,
    required this.speed,
    required this.isUpload,
    this.isTesting = false,
  });

  @override
  State<LiquidSpeedometer> createState() => _LiquidSpeedometerState();
}

class _LiquidSpeedometerState extends State<LiquidSpeedometer>
    with SingleTickerProviderStateMixin {
  late final AnimationController _wave;

  @override
  void initState() {
    super.initState();
    _wave = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 2),
    )..repeat();
  }

  @override
  void dispose() {
    _wave.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final color = widget.isUpload ? kPink : kCyan;
    return Column(
      children: [
        RepaintBoundary(
          child: TweenAnimationBuilder<double>(
            tween: Tween(end: widget.speed),
            duration: const Duration(milliseconds: 380),
            curve: Curves.easeOutCubic,
            builder: (context, animatedSpeed, _) {
              return AnimatedBuilder(
                animation: _wave,
                builder: (context, _) {
                  return SizedBox(
                    width: 300,
                    height: 185,
                    child: CustomPaint(
                      painter: LiquidGaugePainter(
                        speed: animatedSpeed,
                        wavePhase: _wave.value * 2 * pi,
                        isUpload: widget.isUpload,
                        pulse: widget.isTesting
                            ? (sin(_wave.value * 2 * pi) + 1) / 2
                            : 0,
                      ),
                    ),
                  );
                },
              );
            },
          ),
        ),
        const SizedBox(height: 2),
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          crossAxisAlignment: CrossAxisAlignment.baseline,
          textBaseline: TextBaseline.alphabetic,
          children: [
            TweenAnimationBuilder<double>(
              tween: Tween(end: widget.speed),
              duration: const Duration(milliseconds: 380),
              curve: Curves.easeOutCubic,
              builder: (context, value, _) => Text(
                value.toStringAsFixed(value >= 100 ? 0 : 1),
                style: TextStyle(
                  fontSize: 36,
                  fontWeight: FontWeight.w900,
                  color: color,
                  shadows: [
                    Shadow(color: color.withValues(alpha: 0.5), blurRadius: 12),
                  ],
                ),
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
  final double pulse;

  const LiquidGaugePainter({
    required this.speed,
    required this.wavePhase,
    required this.isUpload,
    this.pulse = 0,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height - 28);
    final radius = size.height - 48;
    final rect = Rect.fromCircle(center: center, radius: radius);
    final mainColor = isUpload ? kPink : kCyan;

    // هاله نبض هنگام تست
    if (pulse > 0) {
      final halo = Paint()
        ..color = mainColor.withValues(alpha: 0.05 + pulse * 0.06)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 24);
      canvas.drawCircle(center, radius * (0.72 + pulse * 0.08), halo);
    }

    // کمان پس‌زمینه
    final bgPaint = Paint()
      ..color = const Color(0xFF162032)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 22
      ..strokeCap = StrokeCap.round;
    canvas.drawArc(rect, pi, pi, false, bgPaint);

    // تیک‌ها و برچسب‌های مقیاس لگاریتمی
    final tickPaint = Paint()
      ..color = Colors.white24
      ..strokeWidth = 2;
    for (var i = 0; i < kGaugeTicks.length; i++) {
      final fraction = i / (kGaugeTicks.length - 1);
      final angle = pi + pi * fraction;
      final p1 = center + Offset(cos(angle), sin(angle)) * (radius - 16);
      final p2 = center + Offset(cos(angle), sin(angle)) * (radius + 13);
      canvas.drawLine(p1, p2, tickPaint);

      final label = kGaugeTicks[i].toStringAsFixed(0);
      final textPainter = TextPainter(
        text: TextSpan(
          text: label,
          style: const TextStyle(color: Colors.white38, fontSize: 9),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      final labelPos = center + Offset(cos(angle), sin(angle)) * (radius + 24);
      textPainter.paint(
        canvas,
        labelPos - Offset(textPainter.width / 2, textPainter.height / 2),
      );
    }

    final fillRatio = gaugeFraction(speed);
    final sweepAngle = pi * fillRatio;

    if (fillRatio > 0.005) {
      final liquidColors = isUpload
          ? [kPink, const Color(0xFFFF4B2B), const Color(0xFFFFB703)]
          : [kCyan, const Color(0xFF4FACFE), const Color(0xFF7F00FF)];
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
      canvas.drawArc(rect, pi, sweepAngle, false, liquidPaint);

      // موج در نوک میله مایع
      final tipAngle = pi + sweepAngle;
      final waveCenter = center + Offset(cos(tipAngle), sin(tipAngle)) * radius;
      final waveGlow = Paint()
        ..color = liquidColors.first.withValues(alpha: 0.8)
        ..style = PaintingStyle.fill
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 8);
      canvas.drawCircle(
        waveCenter + Offset(0, sin(wavePhase) * 4.0),
        12,
        waveGlow,
      );
    }

    // عقربه
    final needleAngle = pi + sweepAngle;
    final needleTip =
        center + Offset(cos(needleAngle), sin(needleAngle)) * (radius - 12);
    final glowPaint = Paint()
      ..color = mainColor.withValues(alpha: 0.6)
      ..strokeWidth = 8
      ..strokeCap = StrokeCap.round
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 6);
    final needlePaint = Paint()
      ..color = mainColor
      ..strokeWidth = 4
      ..strokeCap = StrokeCap.round;
    canvas.drawLine(center, needleTip, glowPaint);
    canvas.drawLine(center, needleTip, needlePaint);

    // مرکز عقربه
    canvas.drawCircle(center, 12, Paint()..color = kBgColor);
    canvas.drawCircle(
      center,
      12,
      Paint()
        ..color = mainColor
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3,
    );
    canvas.drawCircle(center, 5, Paint()..color = mainColor);
  }

  @override
  bool shouldRepaint(LiquidGaugePainter old) =>
      old.speed != speed ||
      old.wavePhase != wavePhase ||
      old.isUpload != isUpload ||
      old.pulse != pulse;
}
