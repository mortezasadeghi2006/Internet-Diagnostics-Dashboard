import 'package:flutter/material.dart';

import '../constants.dart';

/// کارت نئومورفیک تیره با سایه سه‌بعدی و ریپل هنگام لمس.
class NeuCard extends StatelessWidget {
  final Widget child;
  final EdgeInsetsGeometry? padding;
  final EdgeInsetsGeometry? margin;
  final Color? color;
  final Border? border;
  final VoidCallback? onTap;
  final double borderRadius;
  final Color? glowColor;

  const NeuCard({
    super.key,
    required this.child,
    this.padding,
    this.margin,
    this.color,
    this.border,
    this.onTap,
    this.borderRadius = 18.0,
    this.glowColor,
  });

  @override
  Widget build(BuildContext context) {
    final effectiveBorder =
        border ??
        Border.all(
          color:
              glowColor?.withValues(alpha: 0.3) ??
              Colors.white.withValues(alpha: 0.08),
          width: 1.2,
        );

    return Container(
      margin: margin,
      decoration: BoxDecoration(
        color: color ?? kCardColor,
        borderRadius: BorderRadius.circular(borderRadius),
        border: effectiveBorder,
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.65),
            blurRadius: 16,
            offset: const Offset(4, 8),
          ),
          BoxShadow(
            color: Colors.white.withValues(alpha: 0.06),
            blurRadius: 8,
            offset: const Offset(-3, -3),
          ),
          if (glowColor != null)
            BoxShadow(
              color: glowColor!.withValues(alpha: 0.2),
              blurRadius: 20,
              spreadRadius: -2,
            ),
        ],
      ),
      child: Material(
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(borderRadius),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(borderRadius),
          splashColor: (glowColor ?? kCyan).withValues(alpha: 0.12),
          child: Padding(
            padding: padding ?? const EdgeInsets.all(16.0),
            child: child,
          ),
        ),
      ),
    );
  }
}
