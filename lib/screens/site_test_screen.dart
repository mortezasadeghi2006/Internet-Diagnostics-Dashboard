import 'dart:async';
import 'dart:io';
import 'package:flutter/material.dart';

import '../models/site_model.dart';
import '../widgets/neu_button.dart';
import '../widgets/neu_card.dart';

class SiteTestScreen extends StatefulWidget {
  final String ip;
  final String country;
  final String countryCode;
  final bool isIranIp;

  const SiteTestScreen({
    super.key,
    required this.ip,
    required this.country,
    required this.countryCode,
    required this.isIranIp,
  });

  @override
  State<SiteTestScreen> createState() => _SiteTestScreenState();
}

class _SiteTestScreenState extends State<SiteTestScreen> {
  bool isTesting = false;
  late bool includeInternational;

  final List<SiteInfo> _domesticSites = const [
    SiteInfo(name: 'گوگل (Google)', domain: 'google.com', icon: Icons.search_rounded),
    SiteInfo(name: 'گیتهاب (GitHub)', domain: 'github.com', icon: Icons.code_rounded),
    SiteInfo(name: 'ویکی‌پدیا (Wikipedia)', domain: 'fa.wikipedia.org', icon: Icons.menu_book_rounded),
    SiteInfo(name: 'سافت ۹۸ (Soft98)', domain: 'soft98.ir', icon: Icons.download_rounded),
    SiteInfo(name: 'ورزش سه (Varzesh3)', domain: 'varzesh3.com', icon: Icons.sports_soccer_rounded),
    SiteInfo(name: 'آپارات (Aparat)', domain: 'aparat.com', icon: Icons.play_circle_fill_rounded),
    SiteInfo(name: 'دیجی‌کالا (Digikala)', domain: 'digikala.com', icon: Icons.shopping_bag_rounded),
  ];

  final List<SiteInfo> _internationalSites = const [
    SiteInfo(name: 'یوتیوب (YouTube)', domain: 'youtube.com', icon: Icons.video_library_rounded, isInternational: true),
    SiteInfo(name: 'جمینای (Gemini)', domain: 'gemini.google.com', icon: Icons.auto_awesome_rounded, isInternational: true),
    SiteInfo(name: 'چت جی‌پی‌تی (ChatGPT)', domain: 'chatgpt.com', icon: Icons.smart_toy_rounded, isInternational: true),
    SiteInfo(name: 'کلود (Claude)', domain: 'claude.ai', icon: Icons.psychology_rounded, isInternational: true),
    SiteInfo(name: 'تلگرام (Telegram)', domain: 'telegram.org', icon: Icons.send_rounded, isInternational: true),
    SiteInfo(name: 'ایکس / توییتر (X)', domain: 'x.com', icon: Icons.alternate_email_rounded, isInternational: true),
  ];

  List<SiteResult> _results = [];

  @override
  void initState() {
    super.initState();
    includeInternational = !widget.isIranIp;
    _runAllSiteTests();
  }

  Future<void> _runAllSiteTests() async {
    if (isTesting) return;

    setState(() {
      isTesting = true;
      _results.clear();
    });

    final targetList = <SiteInfo>[
      ..._domesticSites,
      if (includeInternational) ..._internationalSites,
    ];

    setState(() {
      _results = targetList
          .map((site) => SiteResult(
                site: site,
                latencyMs: -1,
                status: SiteStatus.testing,
              ))
          .toList();
    });

    final futures = targetList.map((site) => _pingSite(site));
    final completedResults = await Future.wait(futures);

    if (mounted) {
      setState(() {
        _results = completedResults;
        isTesting = false;
      });
    }
  }

  Future<SiteResult> _pingSite(SiteInfo site) async {
    final client = HttpClient()
      ..connectionTimeout = const Duration(milliseconds: 2500);

    final sw = Stopwatch()..start();
    try {
      final req = await client
          .headUrl(Uri.parse('https://${site.domain}'))
          .timeout(const Duration(milliseconds: 2500));

      final res =
          await req.close().timeout(const Duration(milliseconds: 2500));
      sw.stop();
      client.close(force: true);

      if (res.statusCode >= 200 && res.statusCode < 400) {
        return SiteResult(
          site: site,
          latencyMs: sw.elapsedMilliseconds.toDouble(),
          status: SiteStatus.success,
        );
      } else {
        return SiteResult(
          site: site,
          latencyMs: sw.elapsedMilliseconds.toDouble(),
          status: SiteStatus.warning,
        );
      }
    } catch (_) {
      sw.stop();
      client.close(force: true);
      return SiteResult(
        site: site,
        latencyMs: -1,
        status: SiteStatus.failed,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      children: [
        NeuCard(
          borderRadius: 18,
          glowColor: const Color(0xFF00F2FE),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: const [
                  Icon(Icons.verified_user_rounded,
                      color: Color(0xFF00F2FE), size: 22),
                  SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'اپ هایی که باید با اینترنت ایران باز بشن',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 15,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Text(
                widget.isIranIp
                    ? 'آی‌پی شناسایی‌شده: ${widget.country} (اینترنت ایران) - تست سایت‌ها و سرویس‌های داخلی'
                    : 'آی‌پی شناسایی‌شده: ${widget.country} (خارج از ایران / فیلترشکن فعال) - شامل بررسی یوتیوب، جمینای، چت‌جی‌پی‌تی و...',
                style: const TextStyle(color: Colors.white70, fontSize: 12),
              ),
              const SizedBox(height: 12),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Expanded(
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Transform.scale(
                          scale: 0.85,
                          child: Switch(
                            value: includeInternational,
                            activeTrackColor: const Color(0xFF00F2FE),
                            onChanged: (val) {
                              setState(() {
                                includeInternational = val;
                              });
                              _runAllSiteTests();
                            },
                          ),
                        ),
                        const Expanded(
                          child: Text(
                            'بررسی سرویس‌های بین‌المللی',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(color: Colors.white70, fontSize: 12),
                          ),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    icon: isTesting
                        ? const SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: Color(0xFF00F2FE),
                            ),
                          )
                        : const Icon(Icons.refresh_rounded,
                            color: Color(0xFF00F2FE)),
                    onPressed: isTesting ? null : _runAllSiteTests,
                  ),
                ],
              ),
            ],
          ),
        ),

        const SizedBox(height: 14),

        ..._results.map((item) => _buildSiteResultTile(item)),

        const SizedBox(height: 18),

        Center(
          child: NeuButton(
            onPressed: isTesting ? null : _runAllSiteTests,
            isLoading: isTesting,
            child: const Text(
              'به‌روزرسانی تست دسترسی',
              style: TextStyle(
                color: Colors.black87,
                fontWeight: FontWeight.bold,
                fontSize: 14,
              ),
            ),
          ),
        ),
        const SizedBox(height: 24),
      ],
    );
  }

  Widget _buildSiteResultTile(SiteResult item) {
    Color badgeColor;
    String statusText;
    IconData statusIcon;

    switch (item.status) {
      case SiteStatus.testing:
        badgeColor = Colors.cyan;
        statusText = 'در حال بررسی...';
        statusIcon = Icons.sync_rounded;
        break;
      case SiteStatus.success:
        badgeColor = const Color(0xFF00E676);
        statusText = '${item.latencyMs.toStringAsFixed(0)} ms (باز می‌شود 🟢)';
        statusIcon = Icons.check_circle_rounded;
        break;
      case SiteStatus.warning:
        badgeColor = const Color(0xFFFFB300);
        statusText = '${item.latencyMs.toStringAsFixed(0)} ms (کند 🟡)';
        statusIcon = Icons.warning_rounded;
        break;
      case SiteStatus.failed:
        badgeColor = const Color(0xFFFF5252);
        statusText = 'مسدود 🔴';
        statusIcon = Icons.cancel_rounded;
        break;
      case SiteStatus.idle:
        badgeColor = Colors.grey;
        statusText = 'آماده';
        statusIcon = Icons.hourglass_empty_rounded;
        break;
    }

    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: NeuCard(
        borderRadius: 14,
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        glowColor: item.status == SiteStatus.success ? badgeColor : null,
        child: Row(
          children: [
            // آیکون سایت
            Container(
              padding: const EdgeInsets.all(9),
              decoration: BoxDecoration(
                color: badgeColor.withOpacity(0.15),
                shape: BoxShape.circle,
              ),
              child: Icon(item.site.icon, color: badgeColor, size: 20),
            ),
            const SizedBox(width: 10),
            // نام و دامنه سایت
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Flexible(
                        child: Text(
                          item.site.name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            color: Colors.white,
                            fontWeight: FontWeight.bold,
                            fontSize: 13,
                          ),
                        ),
                      ),
                      if (item.site.isInternational) ...[
                        const SizedBox(width: 4),
                        Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 5, vertical: 1.5),
                          decoration: BoxDecoration(
                            color: Colors.purple.withOpacity(0.3),
                            borderRadius: BorderRadius.circular(5),
                            border: Border.all(
                                color: Colors.purpleAccent.withOpacity(0.4)),
                          ),
                          child: const Text(
                            'خارجی',
                            style: TextStyle(
                              color: Colors.purpleAccent,
                              fontSize: 9,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                  const SizedBox(height: 2),
                  Text(
                    item.site.domain,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(color: Colors.white38, fontSize: 11),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            // نشانگر وضعیت دسترسی (Pill badge)
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
              decoration: BoxDecoration(
                color: badgeColor.withOpacity(0.12),
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: badgeColor.withOpacity(0.3)),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(statusIcon, color: badgeColor, size: 14),
                  const SizedBox(width: 4),
                  Text(
                    statusText,
                    style: TextStyle(
                      color: badgeColor,
                      fontWeight: FontWeight.bold,
                      fontSize: 11,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
