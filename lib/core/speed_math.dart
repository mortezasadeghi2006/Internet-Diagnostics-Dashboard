import 'dart:math';

/// توابع خالص ریاضی تست سرعت — بدون وابستگی به فلاتر تا قابل تست واحد باشند.
///
/// ایده اصلی اصلاح باگ سرعت: به‌جای شمردن «درخواست‌های کامل‌شده»،
/// نمونه‌های (زمان، بایت تجمعی) ثبت می‌شود و سرعت نهایی از اختلاف
/// بایت تجمعی در دو لحظه دقیق پنجره سنجش به دست می‌آید.

/// یک نمونه از بایت تجمعی در یک لحظه.
class ByteSample {
  final int timeMs;
  final int cumulativeBytes;
  const ByteSample(this.timeMs, this.cumulativeBytes);
}

/// تبدیل بایت و میکروثانیه به مگابیت بر ثانیه.
/// bytes*8 بیت است و تقسیم بر میکروثانیه یعنی مگابیت بر ثانیه.
double mbpsFromBytes(int bytes, int microseconds) {
  if (microseconds <= 0) return 0;
  return (bytes * 8.0) / microseconds;
}

/// بایت تجمعی در لحظه [timeMs] با درون‌یابی خطی بین دو نمونه مجاور.
/// نمونه‌ها باید بر اساس زمان مرتب باشند.
double cumulativeBytesAt(List<ByteSample> samples, int timeMs) {
  if (samples.isEmpty) return 0;
  if (timeMs <= samples.first.timeMs) {
    return samples.first.cumulativeBytes.toDouble();
  }
  if (timeMs >= samples.last.timeMs) {
    return samples.last.cumulativeBytes.toDouble();
  }
  // جستجوی دودویی برای نمونه قبل از لحظه موردنظر
  var lo = 0;
  var hi = samples.length - 1;
  while (lo < hi) {
    final mid = (lo + hi + 1) ~/ 2;
    if (samples[mid].timeMs <= timeMs) {
      lo = mid;
    } else {
      hi = mid - 1;
    }
  }
  final a = samples[lo];
  final b = samples[lo + 1];
  final span = b.timeMs - a.timeMs;
  if (span <= 0) return b.cumulativeBytes.toDouble();
  final ratio = (timeMs - a.timeMs) / span;
  return a.cumulativeBytes + (b.cumulativeBytes - a.cumulativeBytes) * ratio;
}

/// سرعت متوسط دقیق در پنجره [startMs, endMs] بر حسب Mbps.
/// گرم‌شدن (warmup) با انتخاب startMs بعد از آن حذف می‌شود و
/// دمِ درخواست‌های در حال انجام بعد از endMs شمرده نمی‌شود.
double windowRateMbps(List<ByteSample> samples, int startMs, int endMs) {
  if (endMs <= startMs || samples.length < 2) return 0;
  final bytes =
      cumulativeBytesAt(samples, endMs) - cumulativeBytesAt(samples, startMs);
  if (bytes <= 0) return 0;
  return mbpsFromBytes(bytes.round(), (endMs - startMs) * 1000);
}

/// سرعت لحظه‌ای با پنجره لغزان [windowMs] میلی‌ثانیه‌ای برای گیج و نمودار.
double slidingRateMbps(
  List<ByteSample> samples,
  int nowMs, {
  int windowMs = 1000,
}) {
  if (samples.length < 2) return 0;
  final startMs = max(samples.first.timeMs, nowMs - windowMs);
  if (nowMs - startMs < 200) return 0;
  return windowRateMbps(samples, startMs, nowMs);
}

double median(List<num> values) {
  if (values.isEmpty) return 0;
  final sorted = List<num>.from(values)..sort();
  final mid = sorted.length ~/ 2;
  if (sorted.length.isOdd) return sorted[mid].toDouble();
  return (sorted[mid - 1] + sorted[mid]) / 2.0;
}

/// جیتر: میانگین قدرمطلق اختلاف نمونه‌های متوالی پینگ.
double jitterOf(List<num> samples) {
  if (samples.length < 2) return 0;
  var sum = 0.0;
  for (var i = 1; i < samples.length; i++) {
    sum += (samples[i] - samples[i - 1]).abs();
  }
  return sum / (samples.length - 1);
}

/// درصد افت بسته از روی تعداد تلاش موفق و کل تلاش‌ها.
double lossPercent(int succeeded, int attempted) {
  if (attempted <= 0) return 0;
  return (attempted - succeeded) * 100.0 / attempted;
}

/// نسبت پر شدن گیج با مقیاس لگاریتمی تا ۱۰۰۰ مگابیت اشباع نشود.
/// نقاط تیک گیج: ۰، ۱، ۵، ۱۰، ۲۵، ۵۰، ۱۰۰، ۲۵۰، ۵۰۰، ۱۰۰۰
const List<double> kGaugeTicks = [0, 1, 5, 10, 25, 50, 100, 250, 500, 1000];

double gaugeFraction(double mbps) {
  if (mbps <= 0) return 0;
  if (mbps >= kGaugeTicks.last) return 1;
  for (var i = 1; i < kGaugeTicks.length; i++) {
    if (mbps <= kGaugeTicks[i]) {
      final lo = kGaugeTicks[i - 1];
      final hi = kGaugeTicks[i];
      // درون‌یابی لگاریتمی داخل هر بازه (به‌جز بازه اول که از صفر شروع می‌شود)
      final t = lo <= 0
          ? mbps / hi
          : (log(mbps) - log(lo)) / (log(hi) - log(lo));
      return ((i - 1) + t) / (kGaugeTicks.length - 1);
    }
  }
  return 1;
}

/// درجه کیفیت کلی اتصال بر اساس همه شاخص‌ها، نه فقط دانلود و پینگ.
class QualityGrade {
  final String label;
  final String emoji;
  final bool gaming;
  final bool streaming4k;
  final bool videoCall;
  final String bufferbloatLabel;

  const QualityGrade({
    required this.label,
    required this.emoji,
    required this.gaming,
    required this.streaming4k,
    required this.videoCall,
    required this.bufferbloatLabel,
  });
}

QualityGrade gradeConnection({
  required double downloadMbps,
  required double uploadMbps,
  required double pingMs,
  required double jitterMs,
  required double loss,
  double? loadedPingMs,
}) {
  // بافربلوت: افزایش پینگ زیر بار دانلود
  var bloat = 'نامشخص';
  if (loadedPingMs != null) {
    final delta = loadedPingMs - pingMs;
    if (delta < 30) {
      bloat = 'عالی (کمتر از ۳۰ms افزایش)';
    } else if (delta < 80) {
      bloat = 'خوب';
    } else if (delta < 200) {
      bloat = 'متوسط — زیر بار کند می‌شود';
    } else {
      bloat = 'ضعیف — بافربلوت شدید';
    }
  }

  final gaming = pingMs < 80 && jitterMs < 20 && loss < 1 && downloadMbps > 5;
  final streaming4k = downloadMbps > 25;
  final videoCall = uploadMbps > 3 && downloadMbps > 5 && jitterMs < 40;

  // امتیاز ترکیبی ۰ تا ۱۰۰
  var score = 0.0;
  score += min(downloadMbps / 100, 1) * 35;
  score += min(uploadMbps / 50, 1) * 20;
  score += max(0, 1 - pingMs / 200) * 25;
  score += max(0, 1 - jitterMs / 50) * 10;
  score += max(0, 1 - loss / 10) * 10;

  final String label;
  final String emoji;
  if (score >= 80) {
    label = 'عالی';
    emoji = '🚀';
  } else if (score >= 60) {
    label = 'خوب';
    emoji = '🟢';
  } else if (score >= 40) {
    label = 'متوسط';
    emoji = '🟡';
  } else if (score >= 20) {
    label = 'ضعیف';
    emoji = '🟠';
  } else {
    label = 'خیلی ضعیف';
    emoji = '🔴';
  }

  return QualityGrade(
    label: label,
    emoji: emoji,
    gaming: gaming,
    streaming4k: streaming4k,
    videoCall: videoCall,
    bufferbloatLabel: bloat,
  );
}

/// نتیجه محاسبه زیرشبکه IPv4.
class SubnetInfo {
  final String network;
  final String broadcast;
  final String firstHost;
  final String lastHost;
  final String netmask;
  final int prefix;
  final int totalAddresses;
  final int usableHosts;

  const SubnetInfo({
    required this.network,
    required this.broadcast,
    required this.firstHost,
    required this.lastHost,
    required this.netmask,
    required this.prefix,
    required this.totalAddresses,
    required this.usableHosts,
  });
}

int? _parseIpv4(String ip) {
  final parts = ip.trim().split('.');
  if (parts.length != 4) return null;
  var value = 0;
  for (final part in parts) {
    final n = int.tryParse(part);
    if (n == null || n < 0 || n > 255) return null;
    value = (value << 8) | n;
  }
  return value;
}

String _ipv4ToString(int value) =>
    '${(value >> 24) & 0xFF}.${(value >> 16) & 0xFF}.'
    '${(value >> 8) & 0xFF}.${value & 0xFF}';

/// محاسبه زیرشبکه از ورودی‌هایی مثل 192.168.1.10/24 یا آی‌پی + ماسک جدا.
SubnetInfo? calculateSubnet(String input, [String? maskInput]) {
  var ipPart = input.trim();
  int? prefix;

  if (ipPart.contains('/')) {
    final pieces = ipPart.split('/');
    if (pieces.length != 2) return null;
    ipPart = pieces[0].trim();
    prefix = int.tryParse(pieces[1].trim());
    if (prefix == null) {
      // شاید ماسک به شکل 255.255.255.0 بعد از اسلش آمده باشد
      final mask = _parseIpv4(pieces[1].trim());
      if (mask == null) return null;
      prefix = _prefixFromMask(mask);
      if (prefix == null) return null;
    }
  } else if (maskInput != null && maskInput.trim().isNotEmpty) {
    final maskText = maskInput.trim().replaceFirst('/', '');
    prefix = int.tryParse(maskText);
    if (prefix == null) {
      final mask = _parseIpv4(maskText);
      if (mask == null) return null;
      prefix = _prefixFromMask(mask);
      if (prefix == null) return null;
    }
  }
  prefix ??= 24;
  if (prefix < 0 || prefix > 32) return null;

  final ip = _parseIpv4(ipPart);
  if (ip == null) return null;

  final mask = prefix == 0 ? 0 : (0xFFFFFFFF << (32 - prefix)) & 0xFFFFFFFF;
  final network = ip & mask;
  final broadcast = network | (~mask & 0xFFFFFFFF);
  final total = 1 << (32 - prefix);
  final usable = prefix >= 31 ? total : total - 2;
  final first = prefix >= 31 ? network : network + 1;
  final last = prefix >= 31 ? broadcast : broadcast - 1;

  return SubnetInfo(
    network: _ipv4ToString(network),
    broadcast: _ipv4ToString(broadcast),
    firstHost: _ipv4ToString(first),
    lastHost: _ipv4ToString(last),
    netmask: _ipv4ToString(mask),
    prefix: prefix,
    totalAddresses: total,
    usableHosts: usable,
  );
}

int? _prefixFromMask(int mask) {
  var count = 0;
  var seenZero = false;
  for (var i = 31; i >= 0; i--) {
    final bit = (mask >> i) & 1;
    if (bit == 1) {
      if (seenZero) return null; // ماسک نامعتبر
      count++;
    } else {
      seenZero = true;
    }
  }
  return count;
}
