import 'dart:async';
import 'dart:io';

import '../constants.dart';
import '../core/speed_math.dart';

class DnsResult {
  final List<String> addresses;
  final int elapsedMs;
  const DnsResult(this.addresses, this.elapsedMs);
}

class TcpPingResult {
  final List<int> samplesMs;
  final int failures;
  const TcpPingResult(this.samplesMs, this.failures);

  int? get minMs =>
      samplesMs.isEmpty ? null : samplesMs.reduce((a, b) => a < b ? a : b);
  int? get maxMs =>
      samplesMs.isEmpty ? null : samplesMs.reduce((a, b) => a > b ? a : b);
  double? get avgMs => samplesMs.isEmpty
      ? null
      : samplesMs.reduce((a, b) => a + b) / samplesMs.length;
  double get jitterMs => jitterOf(samplesMs);
}

class PortResult {
  final int port;
  final String service;
  final bool open;
  final int? elapsedMs;
  const PortResult(this.port, this.service, this.open, this.elapsedMs);
}

class HttpInspectResult {
  final int statusCode;
  final String finalUrl;
  final int redirectCount;
  final int elapsedMs;
  final Map<String, String> headers;
  const HttpInspectResult({
    required this.statusCode,
    required this.finalUrl,
    required this.redirectCount,
    required this.elapsedMs,
    required this.headers,
  });
}

/// ابزارهای شبکه بخش چهارم؛ همه با dart:io و بدون پکیج اضافه.
class NetworkToolsService {
  Future<DnsResult> dnsLookup(String host) async {
    final clean = host
        .trim()
        .replaceFirst(RegExp(r'^https?://'), '')
        .split('/')
        .first
        .split(':')
        .first;
    if (clean.isEmpty) throw const FormatException('دامنه خالی است');
    final sw = Stopwatch()..start();
    final addresses = await InternetAddress.lookup(clean)
        .timeout(const Duration(seconds: 6));
    sw.stop();
    return DnsResult(
      addresses.map((a) => a.address).toList(),
      sw.elapsedMilliseconds,
    );
  }

  /// پینگ TCP: زمان برقراری اتصال به host:port در چند نمونه.
  Future<TcpPingResult> tcpPing(
    String host,
    int port, {
    int count = 5,
    void Function(int? ms)? onSample,
  }) async {
    final samples = <int>[];
    var failures = 0;
    for (var i = 0; i < count; i++) {
      final sw = Stopwatch()..start();
      Socket? socket;
      try {
        socket = await Socket.connect(
          host.trim(),
          port,
          timeout: const Duration(seconds: 4),
        );
        sw.stop();
        samples.add(sw.elapsedMilliseconds);
        onSample?.call(sw.elapsedMilliseconds);
      } catch (_) {
        failures++;
        onSample?.call(null);
      } finally {
        socket?.destroy();
      }
      if (i < count - 1) {
        await Future<void>.delayed(const Duration(milliseconds: 300));
      }
    }
    return TcpPingResult(samples, failures);
  }

  static const List<(int, String)> commonPorts = [
    (80, 'HTTP'),
    (443, 'HTTPS'),
    (53, 'DNS'),
    (22, 'SSH'),
    (21, 'FTP'),
    (25, 'SMTP'),
    (110, 'POP3'),
    (143, 'IMAP'),
    (993, 'IMAPS'),
    (995, 'POP3S'),
    (3306, 'MySQL'),
    (5432, 'PostgreSQL'),
    (6379, 'Redis'),
    (8080, 'HTTP-Alt'),
    (8443, 'HTTPS-Alt'),
    (3389, 'RDP'),
    (27015, 'بازی (Steam)'),
    (51820, 'WireGuard'),
  ];

  /// بررسی باز بودن پورت‌های رایج؛ نتیجه‌ها تدریجی گزارش می‌شوند.
  Future<List<PortResult>> checkPorts(
    String host, {
    void Function(PortResult result)? onResult,
  }) async {
    final clean = host
        .trim()
        .replaceFirst(RegExp(r'^https?://'), '')
        .split('/')
        .first
        .split(':')
        .first;
    final results = <PortResult>[];
    // هم‌زمان ولی با سقف موازی‌سازی برای فشار نیاوردن به شبکه
    const batchSize = 6;
    for (var start = 0; start < commonPorts.length; start += batchSize) {
      final batch = commonPorts.skip(start).take(batchSize);
      final batchResults = await Future.wait(
        batch.map((entry) async {
          final (port, service) = entry;
          final sw = Stopwatch()..start();
          Socket? socket;
          try {
            socket = await Socket.connect(
              clean,
              port,
              timeout: const Duration(milliseconds: 2500),
            );
            sw.stop();
            return PortResult(port, service, true, sw.elapsedMilliseconds);
          } catch (_) {
            return PortResult(port, service, false, null);
          } finally {
            socket?.destroy();
          }
        }),
      );
      for (final result in batchResults) {
        results.add(result);
        onResult?.call(result);
      }
    }
    return results;
  }

  /// بازرسی هدر و وضعیت یک آدرس؛ ریدایرکت‌ها دستی دنبال می‌شوند تا شمرده شوند.
  Future<HttpInspectResult> inspectHttp(String rawUrl) async {
    var url = rawUrl.trim();
    if (!url.startsWith('http://') && !url.startsWith('https://')) {
      url = 'https://$url';
    }
    var uri = Uri.parse(url);
    final client = HttpClient()..connectionTimeout = const Duration(seconds: 6);
    final sw = Stopwatch()..start();
    try {
      var redirects = 0;
      while (true) {
        final req = await client
            .getUrl(uri)
            .timeout(const Duration(seconds: 8));
        req.followRedirects = false;
        req.headers.set('User-Agent', kUserAgent);
        final res = await req.close().timeout(const Duration(seconds: 8));
        final isRedirect = res.statusCode >= 300 && res.statusCode < 400;
        final location = res.headers.value(HttpHeaders.locationHeader);
        if (isRedirect && location != null && redirects < 8) {
          await res.drain<void>().timeout(const Duration(seconds: 2));
          uri = uri.resolve(location);
          redirects++;
          continue;
        }
        sw.stop();
        final headers = <String, String>{};
        res.headers.forEach((name, values) {
          headers[name] = values.join(', ');
        });
        unawaited(res.drain<void>().catchError((_) {}));
        return HttpInspectResult(
          statusCode: res.statusCode,
          finalUrl: uri.toString(),
          redirectCount: redirects,
          elapsedMs: sw.elapsedMilliseconds,
          headers: headers,
        );
      }
    } finally {
      client.close(force: true);
    }
  }
}

void unawaited(Future<void> future) {}
