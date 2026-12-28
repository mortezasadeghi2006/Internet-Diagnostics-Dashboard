import 'dart:convert';
import 'dart:io';

import '../constants.dart';
import '../core/formatters.dart';

class IpInfo {
  final String ip;
  final String countryCode;
  final String? colo;
  final String? tlsVersion;
  final String? httpVersion;

  const IpInfo({
    required this.ip,
    required this.countryCode,
    this.colo,
    this.tlsVersion,
    this.httpVersion,
  });

  bool get isIran => countryCode.toUpperCase() == 'IR';
  String get countryLabel => '${countryFlag(countryCode)} $countryCode';
}

/// دریافت آی‌پی عمومی و کشور از Cloudflare trace.
class IpInfoService {
  Future<IpInfo> fetch() async {
    final client = HttpClient()..connectionTimeout = const Duration(seconds: 5);
    try {
      final req = await client
          .getUrl(Uri.parse('$kCloudflareHost/cdn-cgi/trace'))
          .timeout(const Duration(seconds: 5));
      req.headers.set('User-Agent', kUserAgent);
      final res = await req.close().timeout(const Duration(seconds: 5));
      if (res.statusCode != 200) {
        throw HttpException('کد پاسخ ${res.statusCode}');
      }
      final text = await res.transform(utf8.decoder).join();
      final map = <String, String>{};
      for (final line in text.trim().split('\n')) {
        final eq = line.indexOf('=');
        if (eq > 0) map[line.substring(0, eq)] = line.substring(eq + 1);
      }
      final ip = map['ip'];
      if (ip == null || ip.isEmpty) {
        throw const HttpException('آی‌پی در پاسخ نبود');
      }
      return IpInfo(
        ip: ip,
        countryCode: map['loc'] ?? '??',
        colo: map['colo'],
        tlsVersion: map['tls'],
        httpVersion: map['http'],
      );
    } finally {
      client.close(force: true);
    }
  }
}
