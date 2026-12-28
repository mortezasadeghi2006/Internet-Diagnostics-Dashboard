import 'package:flutter/material.dart';

import '../constants.dart';

/// دکمه گرادیانی با انیمیشن فشرده‌شدن هنگام لمس و ریپل قابل مشاهده.
class NeuButton extends StatefulWidget {
  final VoidCallback? onPressed;
  final Widget child;
  final List<Color> gradientColors;
  final bool isLoading;
  final String loadingText;

  const NeuButton({
    super.key,
    required this.onPressed,
    required this.child,
    this.gradientColors = const [kCyan, Color(0xFF4FACFE)],
    this.isLoading = false,
    this.loadingText = 'در حال آزمایش...',
  });

  @override
  State<NeuButton> createState() => _NeuButtonState();
}

class _NeuButtonState extends State<NeuButton> {
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    final disabled = widget.onPressed == null;
    return AnimatedScale(
      scale: _pressed && !disabled ? 0.96 : 1.0,
      duration: const Duration(milliseconds: 110),
      curve: Curves.easeOut,
      child: Container(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(30),
          gradient: LinearGradient(
            colors: disabled
                ? [Colors.grey.shade800, Colors.grey.shade900]
                : widget.gradientColors,
            begin: Alignment.topRight,
            end: Alignment.bottomLeft,
          ),
          boxShadow: disabled
              ? []
              : [
                  BoxShadow(
                    color: widget.gradientColors.first.withValues(alpha: 0.45),
                    blurRadius: 18,
                    offset: const Offset(0, 8),
                  ),
                ],
        ),
        child: Material(
          color: Colors.transparent,
          borderRadius: BorderRadius.circular(30),
          child: InkWell(
            borderRadius: BorderRadius.circular(30),
            splashColor: Colors.white.withValues(alpha: 0.25),
            onTapDown: disabled ? null : (_) => setState(() => _pressed = true),
            onTapCancel: () => setState(() => _pressed = false),
            onTap: disabled
                ? null
                : () {
                    setState(() => _pressed = false);
                    widget.onPressed?.call();
                  },
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 36, vertical: 16),
              child: widget.isLoading
                  ? Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const SizedBox(
                          width: 20,
                          height: 20,
                          child: CircularProgressIndicator(
                            strokeWidth: 2.5,
                            color: Colors.white,
                          ),
                        ),
                        const SizedBox(width: 12),
                        Text(
                          widget.loadingText,
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 16,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ],
                    )
                  : Opacity(opacity: disabled ? 0.5 : 1, child: widget.child),
            ),
          ),
        ),
      ),
    );
  }
}
