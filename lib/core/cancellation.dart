/// توکن لغو ساده برای متوقف‌کردن عملیات طولانی (تست سرعت و دانلود).
/// به‌جای پرچم‌های پراکنده در هر صفحه، یک منبع واحد حقیقت داریم.
class CancellationToken {
  bool _cancelled = false;
  final List<void Function()> _listeners = [];

  bool get isCancelled => _cancelled;

  void cancel() {
    if (_cancelled) return;
    _cancelled = true;
    for (final listener in List.of(_listeners)) {
      try {
        listener();
      } catch (_) {
        // خطای یک شنونده نباید بقیه را متوقف کند
      }
    }
    _listeners.clear();
  }

  /// ثبت کال‌بک هنگام لغو (مثلاً بستن HttpClient برای قطع فوری).
  /// اگر همین حالا لغو شده باشد، کال‌بک بلافاصله اجرا می‌شود.
  void onCancel(void Function() listener) {
    if (_cancelled) {
      listener();
    } else {
      _listeners.add(listener);
    }
  }
}

class CancelledException implements Exception {
  const CancelledException();
  @override
  String toString() => 'عملیات لغو شد';
}
