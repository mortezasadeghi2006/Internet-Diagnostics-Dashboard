import 'package:flutter/material.dart';

/// انیمیشن ورود پلکانی (محو + لغزش) برای کارت‌ها و ردیف‌ها.
/// با [index] تأخیر هر آیتم بیشتر می‌شود تا حس موج داشته باشد.
class EntranceAnimation extends StatelessWidget {
  final Widget child;
  final int index;

  const EntranceAnimation({super.key, required this.child, this.index = 0});

  @override
  Widget build(BuildContext context) {
    // احترام به تنظیم کاهش حرکت سیستم
    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    if (reduceMotion) return child;
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: Duration(milliseconds: 420 + ((index > 10 ? 10 : index) * 55)),
      curve: Curves.easeOutCubic,
      builder: (context, value, child) {
        return Opacity(
          opacity: value.clamp(0.0, 1.0),
          child: Transform.translate(
            offset: Offset(0, 18 * (1 - value)),
            child: child,
          ),
        );
      },
      child: child,
    );
  }
}
