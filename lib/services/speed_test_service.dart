import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'dart:typed_data';

import '../constants.dart';
import '../core/cancellation.dart';
import '../core/speed_math.dart';

enum ServerMode { auto, iran, international }

class TestSource {
  final String label;
  final String pingUrl;
  final List<String> downloadUrls;
  final String uploadUrl;
  final bool followRedirects;
  final bool isIran;

  const TestSource({
    required this.label,
    required this.pingUrl,
    required this.downloadUrls,
    required this.uploadUrl,
    this.followRedirects = false,
    this.isIran = false,
  });

  String get hostKey {
    final uri = Uri.tryParse(uploadUrl);
    return uri == null ? uploadUrl : '${uri.host}:${uri.port}';
  }
}

class PingResult {
  final double medianMs;
  final double jitterMs;
  final double lossPercent;
  final List<int> samples;

  const PingResult({
    required this.medianMs,
    required this.jitterMs,
    required this.lossPercent,
    required this.samples,
  });
}

typedef SpeedProgress = void Function(double instantMbps, double elapsedSec);

/// موتور تست سرعت.
///
/// روش سنجش (اصلاح باگ نسخه قبلی):
/// نمونه‌های «زمان + بایت تجمعی» هر ۱۰۰ میلی‌ثانیه ثبت می‌شود و سرعت نهایی
/// از اختلاف بایت تجمعی بین لحظه شروع پنجره (بعد از گرم‌شدن) و لحظه پایان
/// ثابت پنجره، با درون‌یابی خطی، محاسبه می‌شود. در نسخه قبلی آپلود، حجم کامل
/// هر درخواستی که بعد از گرم‌شدن «تمام» می‌شد شمرده می‌شد؛ یعنی بایت‌های
/// دوره گرم‌شدن هم حساب می‌شدند و دمِ کندِ آخرین درخواست‌ها نتیجه را خراب
/// می‌کرد. این‌جا بایت‌ها همان لحظه‌ای که واقعاً ارسال/دریافت می‌شوند شمرده
/// می‌شوند و پنجره در زمان ثابت بسته می‌شود.
class SpeedTestService {
  static const int warmupMs = 2000;
  static const int windowEndMs = 10000; // ۲ ثانیه گرم‌شدن + ۸ ثانیه سنجش
  static const int downloadWorkers = 6;
  static const int uploadWorkers = 4;

  /// داده تصادفی تراکم‌ناپذیر برای آپلود؛ صفرهای قبلی با VPN/پروکسی
  /// فشرده می‌شدند و سرعت را مصنوعی بالا نشان می‌دادند.
  static final Uint8List _randomPayload = _makeRandomPayload(1024 * 1024);

  static Uint8List _makeRandomPayload(int size) {
    final rng = Random(0x1DD);
    final data = Uint8List(size);
    for (var i = 0; i < size; i++) {
      data[i] = rng.nextInt(256);
    }
    return data;
  }

  // ---------------------------------------------------------------- سرورها

  Future<List<List<String>>> _fetchOoklaUrls(bool iran) async {
    final fallback = iran
        ? [
            [
              'تهران — همراه اول',
              'http://rhaspd2.mci.ir:8080/speedtest/upload.php',
            ],
            [
              'تهران — آسیا‌تک',
              'http://speedtest.asiatech.com:8080/speedtest/upload.php',
            ],
            [
              'تهران — سیستک',
              'http://speedtest.systec-co.com:8080/speedtest/upload.php',
            ],
          ]
        : [
            [
              'استکهلم — Tele2',
              'http://stb-speedtest-1.tele2.net:8080/speedtest/upload.php',
            ],
            [
              'استکهلم — Telenor',
              'http://speedtest.telenor.se:8080/speedtest/upload.php',
            ],
            [
              'استکهلم — RETN',
              'http://speedtest-sto.retn.net:8080/speedtest/upload.php',
            ],
          ];

    final client = HttpClient()..connectionTimeout = const Duration(seconds: 4);
    try {
      final api = iran
          ? 'https://www.speedtest.net/api/js/servers?engine=js&limit=8&lat=35.6892&lon=51.3890'
          : 'https://www.speedtest.net/api/js/servers?engine=js&limit=10';
      final req = await client
          .getUrl(Uri.parse(api))
          .timeout(const Duration(seconds: 4));
      req.headers.set('User-Agent', kUserAgent);
      req.headers.set('Accept', 'application/json');
      final res = await req.close().timeout(const Duration(seconds: 4));
      if (res.statusCode != 200) return fallback;
      final body = await res.transform(utf8.decoder).join();
      final decoded = jsonDecode(body);
      if (decoded is! List || decoded.isEmpty) return fallback;
      final result = <List<String>>[];
      final seenHosts = <String>{};
      for (final item in decoded.take(iran ? 6 : 8)) {
        if (item is! Map) continue;
        final url = item['url']?.toString() ?? '';
        final sponsor = item['sponsor']?.toString() ?? '';
        final name = item['name']?.toString() ?? '';
        final host = Uri.tryParse(url)?.host ?? '';
        if (url.isEmpty || host.isEmpty || !seenHosts.add(host)) continue;
        result.add(['$name ($sponsor)', url]);
      }
      return result.isEmpty ? fallback : result;
    } catch (_) {
      return fallback;
    } finally {
      client.close(force: true);
    }
  }

  /// پروب سبک سرور با latency.txt به‌جای دانلود عکس ۵۰۰×۵۰۰.
  Future<({TestSource src, int ms})?> _probeOokla(
    List<String> pair,
    bool isIran,
  ) async {
    final upUrl = pair[1];
    final slash = upUrl.lastIndexOf('/');
    final base = slash > 0 ? upUrl.substring(0, slash + 1) : upUrl;
    final probeUri = Uri.parse('${base}latency.txt');
    final client = HttpClient()..connectionTimeout = const Duration(seconds: 4);
    final sw = Stopwatch()..start();
    try {
      final req = await client
          .getUrl(probeUri)
          .timeout(const Duration(seconds: 5));
      req.followRedirects = true;
      req.maxRedirects = 5;
      req.headers.set('User-Agent', kUserAgent);
      final res = await req.close().timeout(const Duration(seconds: 5));
      await res.drain<void>().timeout(const Duration(seconds: 2));
      sw.stop();
      if (res.statusCode >= 400) return null;
      final finalUri = res.redirects.isNotEmpty
          ? res.redirects.last.location
          : probeUri;
      final fstr = finalUri.toString();
      final rbase = fstr.substring(0, fstr.lastIndexOf('/') + 1);
      return (
        src: TestSource(
          label: pair[0],
          pingUrl: '${rbase}latency.txt',
          downloadUrls: [
            for (final s in [
              350,
              500,
              750,
              1000,
              1500,
              2000,
              2500,
              3000,
              3500,
              4000,
            ])
              '${rbase}random${s}x$s.jpg',
          ],
          uploadUrl: '${rbase}upload.php',
          isIran: isIran,
        ),
        ms: sw.elapsedMilliseconds,
      );
    } catch (_) {
      return null;
    } finally {
      client.close(force: true);
    }
  }

  Future<({TestSource src, int ms})?> _probeCloudflare() async {
    final client = HttpClient()..connectionTimeout = const Duration(seconds: 4);
    final sw = Stopwatch()..start();
    try {
      final req = await client
          .getUrl(Uri.parse('$kCloudflareHost/__down?bytes=0'))
          .timeout(const Duration(seconds: 5));
      final res = await req.close().timeout(const Duration(seconds: 5));
      await res.drain<void>().timeout(const Duration(seconds: 2));
      sw.stop();
      if (res.statusCode >= 400) return null;
      return (
        src: TestSource(
          label: 'Cloudflare (بین‌المللی)',
          pingUrl: '$kCloudflareHost/__down?bytes=0',
          downloadUrls: List.generate(
            8,
            (i) => '$kCloudflareHost/__down?bytes=50000000&r=$i',
          ),
          uploadUrl: '$kCloudflareHost/__up',
          followRedirects: true,
        ),
        ms: sw.elapsedMilliseconds,
      );
    } catch (_) {
      return null;
    } finally {
      client.close(force: true);
    }
  }

  /// پیدا کردن و رتبه‌بندی سرورها بر اساس تأخیر پروب؛ تکراری‌ها حذف می‌شوند.
  Future<List<TestSource>> resolveSources(
    ServerMode mode,
    CancellationToken token,
  ) async {
    final probes = <Future<({TestSource src, int ms})?>>[];

    if (mode != ServerMode.international) {
      final iranPairs = await _fetchOoklaUrls(true);
      probes.addAll(iranPairs.map((p) => _probeOokla(p, true)));
    }
    if (mode != ServerMode.iran) {
      final intlPairs = await _fetchOoklaUrls(false);
      probes.addAll(intlPairs.map((p) => _probeOokla(p, false)));
      probes.add(_probeCloudflare());
    }
    if (token.isCancelled) throw const CancelledException();

    final results = await Future.wait(probes);
    final ok = results.whereType<({TestSource src, int ms})>().toList()
      ..sort((a, b) => a.ms.compareTo(b.ms));

    // حذف سرورهای تکراری با هاست یکسان، با حفظ ترتیب رتبه
    final seen = <String>{};
    final sources = <TestSource>[];
    for (final entry in ok) {
      if (seen.add(entry.src.hostKey)) sources.add(entry.src);
    }
    return sources;
  }

  // ------------------------------------------------------------------- پینگ

  /// پینگ روی اتصال گرم keep-alive؛ نمونه اول (هندشیک DNS/TCP/TLS) دور
  /// انداخته می‌شود. در نسخه قبلی هر نمونه اتصال تازه می‌ساخت و هندشیک
  /// داخل «پینگ» و جیتر حساب می‌شد. افت بسته هم واقعاً شمرده می‌شود.
  Future<PingResult?> measurePing(
    TestSource src,
    CancellationToken token, {
    int sampleCount = 10,
  }) async {
    final client = HttpClient()
      ..connectionTimeout = const Duration(seconds: 4)
      ..idleTimeout = const Duration(seconds: 15);
    token.onCancel(() => client.close(force: true));

    Future<int?> oneSample(int i) async {
      final sep = src.pingUrl.contains('?') ? '&' : '?';
      final uri = Uri.parse(
        '${src.pingUrl}${sep}x=${DateTime.now().microsecondsSinceEpoch}.$i',
      );
      final sw = Stopwatch()..start();
      final req = await client.getUrl(uri).timeout(const Duration(seconds: 4));
      req.followRedirects = src.followRedirects;
      req.headers.set('User-Agent', kUserAgent);
      req.headers.set('Cache-Control', 'no-cache');
      final res = await req.close().timeout(const Duration(seconds: 4));
      await res.drain<void>().timeout(const Duration(seconds: 2));
      sw.stop();
      if (res.statusCode >= 400) return null;
      return sw.elapsedMilliseconds;
    }

    try {
      // گرم‌کردن اتصال؛ نتیجه‌اش شمرده نمی‌شود
      try {
        await oneSample(-1);
      } catch (_) {
        // اگر گرم‌کردن هم خطا داد، نمونه‌های اصلی تکلیف را روشن می‌کنند
      }

      final samples = <int>[];
      var attempted = 0;
      for (var i = 0; i < sampleCount; i++) {
        if (token.isCancelled) throw const CancelledException();
        attempted++;
        try {
          final ms = await oneSample(i);
          if (ms != null) samples.add(ms);
        } catch (_) {
          if (token.isCancelled) throw const CancelledException();
          // نمونه ناموفق = افت بسته
        }
      }

      if (samples.length < 2) return null;
      return PingResult(
        medianMs: median(samples),
        jitterMs: jitterOf(samples),
        lossPercent: lossPercent(samples.length, attempted),
        samples: samples,
      );
    } finally {
      client.close(force: true);
    }
  }

  /// پینگ زیر بار دانلود برای سنجش بافربلوت؛ هم‌زمان با دانلود اجرا می‌شود.
  Future<double?> _measureLoadedPing(
    TestSource src,
    CancellationToken token,
    bool Function() isRunning,
  ) async {
    final client = HttpClient()
      ..connectionTimeout = const Duration(seconds: 4)
      ..idleTimeout = const Duration(seconds: 15);
    token.onCancel(() => client.close(force: true));
    final samples = <int>[];
    try {
      // صبر تا پایان گرم‌شدن دانلود، بعد نمونه‌برداری زیر بار کامل
      await Future<void>.delayed(const Duration(milliseconds: warmupMs));
      var i = 0;
      while (isRunning() && !token.isCancelled) {
        try {
          final sep = src.pingUrl.contains('?') ? '&' : '?';
          final uri = Uri.parse(
            '${src.pingUrl}${sep}loaded=${DateTime.now().microsecondsSinceEpoch}.${i++}',
          );
          final sw = Stopwatch()..start();
          final req = await client
              .getUrl(uri)
              .timeout(const Duration(seconds: 4));
          req.followRedirects = src.followRedirects;
          req.headers.set('User-Agent', kUserAgent);
          req.headers.set('Cache-Control', 'no-cache');
          final res = await req.close().timeout(const Duration(seconds: 4));
          await res.drain<void>().timeout(const Duration(seconds: 2));
          sw.stop();
          if (res.statusCode < 400) samples.add(sw.elapsedMilliseconds);
        } catch (_) {
          // زیر بار، خطای گاه‌به‌گاه طبیعی است
        }
        await Future<void>.delayed(const Duration(milliseconds: 400));
      }
    } finally {
      client.close(force: true);
    }
    if (samples.length < 2) return null;
    return median(samples);
  }

  // ---------------------------------------------------------------- دانلود

  Future<({double mbps, double? loadedPingMs})> measureDownload(
    TestSource src,
    CancellationToken token, {
    SpeedProgress? onProgress,
  }) async {
    final sw = Stopwatch()..start();
    final samples = <ByteSample>[const ByteSample(0, 0)];
    var totalCum = 0;
    var running = true;
    final clients = <HttpClient>[];

    void closeAll() {
      for (final c in clients) {
        c.close(force: true);
      }
    }

    token.onCancel(closeAll);

    final sampler = Timer.periodic(const Duration(milliseconds: 100), (_) {
      final nowMs = sw.elapsedMilliseconds;
      samples.add(ByteSample(nowMs, totalCum));
      onProgress?.call(slidingRateMbps(samples, nowMs), nowMs / 1000.0);
    });

    final loadedPingFuture = _measureLoadedPing(src, token, () => running);

    var queueIndex = 0;
    Future<void> worker(int workerId) async {
      final client = HttpClient()
        ..connectionTimeout = const Duration(seconds: 6)
        ..idleTimeout = const Duration(seconds: 15);
      clients.add(client);
      // شروع پلکانی برای جلوگیری از هجوم هم‌زمان اتصال‌ها
      await Future<void>.delayed(Duration(milliseconds: workerId * 80));
      while (running && !token.isCancelled) {
        if (sw.elapsedMilliseconds >= windowEndMs) break;
        final url = src.downloadUrls[queueIndex % src.downloadUrls.length];
        queueIndex++;
        try {
          final req = await client
              .getUrl(Uri.parse(url))
              .timeout(const Duration(seconds: 6));
          req.followRedirects = src.followRedirects;
          req.headers.set('User-Agent', kUserAgent);
          req.headers.set('Cache-Control', 'no-cache');
          final res = await req.close().timeout(const Duration(seconds: 6));
          // صفحه خطا نباید به‌عنوان داده دانلود شمرده شود
          final contentType = res.headers.contentType?.mimeType ?? '';
          if (res.statusCode < 200 ||
              res.statusCode >= 300 ||
              contentType.contains('text/html')) {
            await res.drain<void>().timeout(const Duration(seconds: 2));
            await Future<void>.delayed(const Duration(milliseconds: 200));
            continue;
          }
          await for (final chunk in res) {
            totalCum += chunk.length;
            if (!running ||
                token.isCancelled ||
                sw.elapsedMilliseconds >= windowEndMs) {
              break;
            }
          }
        } catch (_) {
          if (!running || token.isCancelled) break;
          await Future<void>.delayed(const Duration(milliseconds: 200));
        }
      }
    }

    try {
      await Future.wait(List.generate(downloadWorkers, worker))
          .timeout(const Duration(milliseconds: windowEndMs + 8000));
    } on TimeoutException {
      // کارگران گیرکرده با بستن کلاینت‌ها آزاد می‌شوند
    } finally {
      running = false;
      sampler.cancel();
      samples.add(ByteSample(sw.elapsedMilliseconds, totalCum));
      closeAll();
    }

    if (token.isCancelled) throw const CancelledException();
    final mbps = windowRateMbps(samples, warmupMs, windowEndMs);
    double? loadedPing;
    try {
      loadedPing = await loadedPingFuture.timeout(const Duration(seconds: 3));
    } catch (_) {
      loadedPing = null;
    }
    return (mbps: mbps, loadedPingMs: loadedPing);
  }

  // ----------------------------------------------------------------- آپلود

  Future<double> measureUpload(
    TestSource src,
    CancellationToken token, {
    SpeedProgress? onProgress,
  }) async {
    const requestSize = 2 * 1024 * 1024;
    const chunkSize = 32 * 1024;
    final sw = Stopwatch()..start();
    final samples = <ByteSample>[const ByteSample(0, 0)];
    var totalCum = 0;
    var running = true;
    final clients = <HttpClient>[];

    void closeAll() {
      for (final c in clients) {
        c.close(force: true);
      }
    }

    token.onCancel(closeAll);

    final sampler = Timer.periodic(const Duration(milliseconds: 100), (_) {
      final nowMs = sw.elapsedMilliseconds;
      samples.add(ByteSample(nowMs, totalCum));
      onProgress?.call(slidingRateMbps(samples, nowMs), nowMs / 1000.0);
    });

    Future<void> worker(int workerId) async {
      final client = HttpClient()
        ..connectionTimeout = const Duration(seconds: 6)
        ..idleTimeout = const Duration(seconds: 15);
      clients.add(client);
      await Future<void>.delayed(Duration(milliseconds: workerId * 80));
      while (running && !token.isCancelled) {
        if (sw.elapsedMilliseconds >= windowEndMs) break;
        var countedThisRequest = 0;
        try {
          final req = await client
              .postUrl(Uri.parse(src.uploadUrl))
              .timeout(const Duration(seconds: 6));
          req.followRedirects = true;
          req.maxRedirects = 5;
          req.headers.set('User-Agent', kUserAgent);
          req.headers.contentType = ContentType.binary;
          req.contentLength = requestSize;

          var sent = 0;
          var sinceFlush = 0;
          while (sent < requestSize) {
            if (!running ||
                token.isCancelled ||
                sw.elapsedMilliseconds >= windowEndMs) {
              // پنجره بسته شد؛ دمِ درخواست شمرده نمی‌شود
              throw const _WindowClosed();
            }
            final n = min(chunkSize, requestSize - sent);
            final offset =
                (sent + workerId * 65536) % (_randomPayload.length - n);
            req.add(Uint8List.sublistView(_randomPayload, offset, offset + n));
            sent += n;
            sinceFlush += n;
            if (sinceFlush >= 128 * 1024) {
              await req.flush();
              // فقط بایت فلش‌شده (تحویل سوکت) شمرده می‌شود، نه بافر حافظه
              totalCum += sinceFlush;
              countedThisRequest += sinceFlush;
              sinceFlush = 0;
            }
          }
          if (sinceFlush > 0) {
            await req.flush();
            totalCum += sinceFlush;
            countedThisRequest += sinceFlush;
          }
          final res = await req.close().timeout(const Duration(seconds: 15));
          await res.drain<void>().timeout(const Duration(seconds: 4));
          if (res.statusCode >= 400) {
            // سرور درخواست را رد کرده؛ بایت‌هایش نباید سرعت حساب شوند
            totalCum -= countedThisRequest;
            await Future<void>.delayed(const Duration(milliseconds: 300));
          }
        } on _WindowClosed {
          break;
        } catch (_) {
          if (!running || token.isCancelled) break;
          if (sw.elapsedMilliseconds >= windowEndMs) break;
          await Future<void>.delayed(const Duration(milliseconds: 200));
        }
      }
    }

    try {
      await Future.wait(List.generate(uploadWorkers, worker))
          .timeout(const Duration(milliseconds: windowEndMs + 8000));
    } on TimeoutException {
      // بستن کلاینت‌ها در finally کارگران را آزاد می‌کند
    } finally {
      running = false;
      sampler.cancel();
      samples.add(ByteSample(sw.elapsedMilliseconds, totalCum));
      closeAll();
    }

    if (token.isCancelled) throw const CancelledException();
    return windowRateMbps(samples, warmupMs, windowEndMs);
  }
}

class _WindowClosed implements Exception {
  const _WindowClosed();
}
