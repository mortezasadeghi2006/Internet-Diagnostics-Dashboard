import 'package:flutter/material.dart';

import 'neu_card.dart';

/// کارت نمایش یک شاخص (پینگ، دانلود و...) با شمارنده متحرک عدد.
class MetricCard extends StatelessWidget {
  final String title;
  final double? numericValue;
  final String unit;
  final IconData icon;
  final Color accentColor;
  final int fractionDigits;

  const MetricCard({
    super.key,
    required this.title,
    required this.numericValue,
    required this.unit,
    required this.icon,
    required this.accentColor,
    this.fractionDigits = 1,
  });

  @override
  Widget build(BuildContext context) {
    return NeuCard(
      borderRadius: 16,
      padding: const EdgeInsets.all(14),
      glowColor: numericValue != null ? accentColor : null,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded(
                child: Text(
                  title,
                  maxLines: 2,
                  style: const TextStyle(color: Colors.white54, fontSize: 11.5),
                ),
              ),
              const SizedBox(width: 4),
              Icon(icon, color: accentColor, size: 18),
            ],
          ),
          const SizedBox(height: 8),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerRight,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.baseline,
              textBaseline: TextBaseline.alphabetic,
              children: [
                if (numericValue == null)
                  const Text(
                    '-',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 22,
                      fontWeight: FontWeight.bold,
                    ),
                  )
                else
                  TweenAnimationBuilder<double>(
                    tween: Tween(end: numericValue),
                    duration: const Duration(milliseconds: 450),
                    curve: Curves.easeOut,
                    builder: (context, value, _) => Text(
                      value.toStringAsFixed(fractionDigits),
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 22,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                const SizedBox(width: 4),
                Text(
                  unit,
                  style: TextStyle(
                    color: accentColor.withValues(alpha: 0.8),
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
