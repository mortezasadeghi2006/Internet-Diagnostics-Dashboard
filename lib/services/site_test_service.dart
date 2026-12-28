import 'dart:async';
import 'dart:io';

import '../constants.dart';
import '../models/site_model.dart';

/// تست دسترسی یک سایت: زمان تا دریافت هدر پاسخ (TTFB).
class SiteTestService {
  Future<SiteResult> pingSite(SiteInfo site) async {
    final client = HttpClient()
      ..connectionTimeout = const Duration(milliseconds: 3000);
    final sw = Stopwatch()..start();
    try {
      // بسیاری از فایروال‌ها HEAD را مسدود می‌کنند؛ GET شبیه مرورگر می‌فرستیم
      final req = await client
          .getUrl(Uri.parse('https://${site.domain}'))
          .timeout(const Duration(milliseconds: 3000));
      req.headers.set('User-Agent', kUserAgent);
      req.headers.set(
        'Accept',
        'text/html,application/xhtml+xml,application/xml;q=0.9,image/avif,*/*;q=0.8',
      );
      req.headers.set('Accept-Language', 'fa-IR,fa;q=0.9,en-US;q=0.8,en;q=0.7');

      final res = await req.close().timeout(const Duration(milliseconds: 3500));
      sw.stop();
      final code = res.statusCode;
      // بدنه را نمی‌خوانیم؛ فقط هدر برای ما مهم است
      unawaited(res.drain<void>().catchError((_) {}));
      final latency = sw.elapsedMilliseconds.toDouble();

      if (code >= 200 && code < 400) {
        return SiteResult(
          site: site,
          latencyMs: latency,
          status: SiteStatus.success,
          statusCode: code,
        );
      }
      if (code == 401 || code == 403 || code == 451) {
        return SiteResult(
          site: site,
          latencyMs: latency,
          status: SiteStatus.restricted,
          statusCode: code,
        );
      }
      return SiteResult(
        site: site,
        latencyMs: latency,
        status: SiteStatus.warning,
        statusCode: code,
      );
    } on TimeoutException {
      return SiteResult(
        site: site,
        latencyMs: -1,
        status: SiteStatus.failed,
        detail: 'تایم‌اوت 🔴',
      );
    } on HandshakeException {
      return SiteResult(
        site: site,
        latencyMs: -1,
        status: SiteStatus.failed,
        detail: 'قطع در TLS 🔴',
      );
    } on SocketException catch (e) {
      final msg = e.message.toLowerCase().contains('lookup')
          ? 'خطای DNS 🔴'
          : 'قطع اتصال 🔴';
      return SiteResult(
        site: site,
        latencyMs: -1,
        status: SiteStatus.failed,
        detail: msg,
      );
    } catch (_) {
      return SiteResult(
        site: site,
        latencyMs: -1,
        status: SiteStatus.failed,
        detail: 'بی‌پاسخ 🔴',
      );
    } finally {
      client.close(force: true);
    }
  }
}

void unawaited(Future<void> future) {}
