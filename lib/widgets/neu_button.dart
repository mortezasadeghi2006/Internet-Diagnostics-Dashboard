import 'package:flutter/material.dart';

class NeuButton extends StatelessWidget {
  final VoidCallback? onPressed;
  final Widget child;
  final List<Color> gradientColors;
  final bool isLoading;

  const NeuButton({
    super.key,
    required this.onPressed,
    required this.child,
    this.gradientColors = const [Color(0xFF00F2FE), Color(0xFF4FACFE)],
    this.isLoading = false,
  });

  @override
  Widget build(BuildContext context) {
    final disabled = onPressed == null;

    return Container(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(30),
        gradient: LinearGradient(
          colors: disabled
              ? [Colors.grey.shade800, Colors.grey.shade900]
              : gradientColors,
          begin: Alignment.topRight,
          end: Alignment.bottomLeft,
        ),
        boxShadow: disabled
            ? []
            : [
                BoxShadow(
                  color: gradientColors.first.withOpacity(0.45),
                  blurRadius: 18,
                  offset: const Offset(0, 8),
                ),
                BoxShadow(
                  color: Colors.white.withOpacity(0.2),
                  blurRadius: 6,
                  offset: const Offset(-2, -2),
                ),
              ],
      ),
      child: ElevatedButton(
        onPressed: onPressed,
        style: ElevatedButton.styleFrom(
          backgroundColor: Colors.transparent,
          shadowColor: Colors.transparent,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(30),
          ),
          padding: const EdgeInsets.symmetric(horizontal: 36, vertical: 16),
        ),
        child: isLoading
            ? Row(
                mainAxisSize: MainAxisSize.min,
                children: const [
                  SizedBox(
                    width: 20,
                    height: 20,
                    child: CircularProgressIndicator(
                      strokeWidth: 2.5,
                      color: Colors.white,
                    ),
                  ),
                  SizedBox(width: 12),
                  Text(
                    'در حال آزمایش...',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 16,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ],
              )
            : child,
      ),
    );
  }
}
