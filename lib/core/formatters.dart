/// قالب‌بندی اعداد و زمان برای نمایش در رابط کاربری.

String formatBytes(num bytes) {
  final b = bytes.toDouble();
  if (b < 1024) return '${b.round()} B';
  if (b < 1024 * 1024) return '${(b / 1024).toStringAsFixed(1)} KB';
  if (b < 1024 * 1024 * 1024) {
    return '${(b / (1024 * 1024)).toStringAsFixed(1)} MB';
  }
  return '${(b / (1024 * 1024 * 1024)).toStringAsFixed(2)} GB';
}

String formatSpeedBps(double bps) => '${formatBytes(bps)}/s';

String formatMbps(double? mbps) =>
    mbps == null ? '-' : mbps.toStringAsFixed(mbps >= 100 ? 0 : 1);

String formatMs(double? ms) =>
    ms == null ? '-' : ms.toStringAsFixed(ms >= 100 ? 0 : 1);

/// مدت‌زمان به شکل mm:ss یا hh:mm:ss
String formatDuration(Duration d) {
  if (d.isNegative) return '00:00';
  final totalSec = d.inSeconds;
  final h = totalSec ~/ 3600;
  final m = (totalSec % 3600) ~/ 60;
  final s = totalSec % 60;
  String two(int n) => n.toString().padLeft(2, '0');
  return h > 0 ? '${two(h)}:${two(m)}:${two(s)}' : '${two(m)}:${two(s)}';
}

/// برچسب ساعت با «امروز/فردا» برای زمان‌بندی دانلود
String clockLabel(DateTime dt) {
  final now = DateTime.now();
  final time =
      '${dt.hour.toString().padLeft(2, '0')}:${dt.minute.toString().padLeft(2, '0')}';
  final sameDay =
      dt.year == now.year && dt.month == now.month && dt.day == now.day;
  if (sameDay) return 'امروز ساعت $time';
  final tomorrow = now.add(const Duration(days: 1));
  final isTomorrow =
      dt.year == tomorrow.year &&
      dt.month == tomorrow.month &&
      dt.day == tomorrow.day;
  if (isTomorrow) return 'فردا ساعت $time';
  return '${dt.month}/${dt.day} ساعت $time';
}

String countryFlag(String code) {
  if (code.length != 2) return '🌐';
  return String.fromCharCodes(
    code.toUpperCase().codeUnits.map((c) => c + 127397),
  );
}
