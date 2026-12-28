import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:url_launcher/url_launcher.dart';

import '../constants.dart';
import '../models/site_model.dart';
import '../services/site_test_service.dart';
import '../services/storage_service.dart';
import '../widgets/entrance_animation.dart';
import '../widgets/neu_button.dart';
import '../widgets/neu_card.dart';

class SiteTestScreen extends StatefulWidget {
  final String ip;
  final String country;
  final String countryCode;
  final bool isIranIp;
  final bool ipKnown;

  const SiteTestScreen({
    super.key,
    required this.ip,
    required this.country,
    required this.countryCode,
    required this.isIranIp,
    this.ipKnown = true,
  });

  @override
  State<SiteTestScreen> createState() => _SiteTestScreenState();
}

class _SiteTestScreenState extends State<SiteTestScreen> {
  final _service = SiteTestService();
  final TextEditingController _customController = TextEditingController();

  bool isTesting = false;
  bool includeInternational = false;
  bool _userToggledInternational = false;
  bool _sortByLatency = false;
  final List<SiteInfo> _customSites = [];
  List<SiteResult> _results = [];
  int _runGeneration = 0;

  static const List<SiteInfo> _domesticSites = [
    SiteInfo(
      name: 'گوگل (Google)',
      domain: 'google.com',
      icon: Icons.search_rounded,
    ),
    SiteInfo(
      name: 'گیتهاب (GitHub)',
      domain: 'github.com',
      icon: Icons.code_rounded,
    ),
    SiteInfo(
      name: 'ویکی‌پدیا (Wikipedia)',
      domain: 'fa.wikipedia.org',
      icon: Icons.menu_book_rounded,
    ),
    SiteInfo(
      name: 'سافت ۹۸ (Soft98)',
      domain: 'soft98.ir',
      icon: Icons.download_rounded,
    ),
    SiteInfo(
      name: 'ورزش سه (Varzesh3)',
      domain: 'varzesh3.com',
      icon: Icons.sports_soccer_rounded,
    ),
    SiteInfo(
      name: 'آپارات (Aparat)',
      domain: 'aparat.com',
      icon: Icons.play_circle_fill_rounded,
    ),
    SiteInfo(
      name: 'دیجی‌کالا (Digikala)',
      domain: 'digikala.com',
      icon: Icons.shopping_bag_rounded,
    ),
  ];

  static const List<SiteInfo> _internationalSites = [
    SiteInfo(
      name: 'یوتیوب (YouTube)',
      domain: 'youtube.com',
      icon: Icons.video_library_rounded,
      isInternational: true,
    ),
    SiteInfo(
      name: 'جمینای (Gemini)',
      domain: 'gemini.google.com',
      icon: Icons.auto_awesome_rounded,
      isInternational: true,
    ),
    SiteInfo(
      name: 'چت جی‌پی‌تی (ChatGPT)',
      domain: 'chatgpt.com',
      icon: Icons.smart_toy_rounded,
      isInternational: true,
    ),
    SiteInfo(
      name: 'کلود (Claude)',
      domain: 'claude.ai',
      icon: Icons.psychology_rounded,
      isInternational: true,
    ),
    SiteInfo(
      name: 'تلگرام (Telegram)',
      domain: 'telegram.org',
      icon: Icons.send_rounded,
      isInternational: true,
    ),
    SiteInfo(
      name: 'ایکس / توییتر (X)',
      domain: 'x.com',
      icon: Icons.alternate_email_rounded,
      isInternational: true,
    ),
  ];

  @override
  void initState() {
    super.initState();
    // مقدار اولیه از آی‌پی فعلی؛ اگر آی‌پی هنوز نیامده باشد در didUpdateWidget اصلاح می‌شود
    includeInternational = widget.ipKnown && !widget.isIranIp;
    _restoreCustomSites();
  }

  @override
  void didUpdateWidget(SiteTestScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    // اصلاح باگ نسخه قبلی: وقتی آی‌پی بعد از ساخته‌شدن صفحه می‌رسید،
    // سوییچ بین‌المللی روی مقدار پیش‌فرض ایران می‌ماند.
    final ipJustArrived = !oldWidget.ipKnown && widget.ipKnown;
    final iranChanged = oldWidget.isIranIp != widget.isIranIp;
    if ((ipJustArrived || iranChanged) && !_userToggledInternational) {
      includeInternational = !widget.isIranIp;
      if (mounted) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) _runAllSiteTests();
        });
      }
    }
  }

  @override
  void dispose() {
    _customController.dispose();
    super.dispose();
  }

  Future<void> _restoreCustomSites() async {
    final saved = await StorageService.readList('custom_sites');
    if (!mounted) return;
    setState(() {
      _customSites
        ..clear()
        ..addAll(saved.map(SiteInfo.fromJson));
    });
    _runAllSiteTests();
  }

  Future<void> _persistCustomSites() async {
    await StorageService.writeList(
      'custom_sites',
      _customSites.map((s) => s.toJson()).toList(),
    );
  }

  void _addCustomSite() {
    var input = _customController.text.trim();
    if (input.isEmpty) return;
    if (!input.startsWith('http://') && !input.startsWith('https://')) {
      input = 'https://$input';
    }
    final uri = Uri.tryParse(input);
    if (uri == null || uri.host.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('دامنه یا آدرس واردشده معتبر نیست')),
      );
      return;
    }
    final domain = uri.host;
    final exists =
        _customSites.any((s) => s.domain == domain) ||
        _domesticSites.any((s) => s.domain == domain) ||
        _internationalSites.any((s) => s.domain == domain);
    setState(() {
      if (!exists) {
        _customSites.insert(
          0,
          SiteInfo(
            name: domain,
            domain: domain,
            icon: Icons.public_rounded,
            isCustom: true,
          ),
        );
      }
      _customController.clear();
    });
    _persistCustomSites();
    _runAllSiteTests();
  }

  void _removeCustomSite(SiteInfo site) {
    setState(() {
      _customSites.removeWhere((s) => s.domain == site.domain);
      _results.removeWhere((r) => r.site.domain == site.domain);
    });
    _persistCustomSites();
  }

  Future<void> _openInBrowser(SiteInfo site) async {
    final uri = Uri.parse('https://${site.domain}');
    try {
      await launchUrl(uri, mode: LaunchMode.externalApplication);
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('باز کردن مرورگر ممکن نشد: ${site.domain}')),
        );
      }
    }
  }

  List<SiteInfo> get _targetList => [
    ..._customSites,
    ..._domesticSites,
    if (includeInternational) ..._internationalSites,
  ];

  /// نتیجه هر سایت به‌محض آماده‌شدن در لیست می‌نشیند؛ دیگر لازم نیست
  /// همه سایت‌ها تمام شوند تا چیزی دیده شود.
  Future<void> _runAllSiteTests() async {
    if (isTesting) return;
    final generation = ++_runGeneration;
    final targets = _targetList;
    setState(() {
      isTesting = true;
      _results = targets.map(SiteResult.testing).toList();
    });

    var remaining = targets.length;
    for (final site in targets) {
      _service
          .pingSite(site)
          .then((result) {
            if (!mounted || generation != _runGeneration) return;
            setState(() {
              final index = _results.indexWhere(
                (r) => r.site.domain == site.domain,
              );
              if (index >= 0) _results[index] = result;
            });
          })
          .whenComplete(() {
            remaining--;
            if (remaining == 0 && mounted && generation == _runGeneration) {
              setState(() => isTesting = false);
              _persistSummary();
            }
          });
    }
    if (targets.isEmpty && mounted) {
      setState(() => isTesting = false);
    }
  }

  /// فقط سایت‌های ناموفق دوباره تست می‌شوند.
  Future<void> _retryFailed() async {
    if (isTesting) return;
    final failed = _results
        .where(
          (r) =>
              r.status == SiteStatus.failed ||
              r.status == SiteStatus.warning ||
              r.status == SiteStatus.restricted,
        )
        .map((r) => r.site)
        .toList();
    if (failed.isEmpty) return;
    final generation = ++_runGeneration;
    setState(() {
      isTesting = true;
      for (final site in failed) {
        final index = _results.indexWhere((r) => r.site.domain == site.domain);
        if (index >= 0) _results[index] = SiteResult.testing(site);
      }
    });
    var remaining = failed.length;
    for (final site in failed) {
      _service
          .pingSite(site)
          .then((result) {
            if (!mounted || generation != _runGeneration) return;
            setState(() {
              final index = _results.indexWhere(
                (r) => r.site.domain == site.domain,
              );
              if (index >= 0) _results[index] = result;
            });
          })
          .whenComplete(() {
            remaining--;
            if (remaining == 0 && mounted && generation == _runGeneration) {
              setState(() => isTesting = false);
              _persistSummary();
            }
          });
    }
  }

  Future<void> _persistSummary() async {
    await StorageService.writeList(
      'site_test_last',
      _results.map((r) => r.toJson()).toList(),
    );
  }

  Future<void> _copyReport() async {
    final buffer = StringBuffer('گزارش تست دسترسی سایت‌ها (IDD)\n');
    buffer.writeln('آی‌پی: ${widget.ip} (${widget.country})');
    for (final r in _visibleResults) {
      final status = switch (r.status) {
        SiteStatus.success => 'باز می‌شود ${r.latencyMs.toStringAsFixed(0)}ms',
        SiteStatus.restricted => 'محدود/تحریم (${r.statusCode ?? 403})',
        SiteStatus.warning => 'خطای ${r.statusCode ?? '-'}',
        SiteStatus.failed => r.detail ?? 'بی‌پاسخ',
        SiteStatus.testing => 'در حال بررسی',
        SiteStatus.idle => 'آماده',
      };
      buffer.writeln('${r.site.name} (${r.site.domain}): $status');
    }
    await Clipboard.setData(ClipboardData(text: buffer.toString()));
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('گزارش در کلیپ‌بورد کپی شد')),
      );
    }
  }

  List<SiteResult> get _visibleResults {
    final list = List<SiteResult>.of(_results);
    if (_sortByLatency) {
      list.sort((a, b) {
        final av = a.latencyMs < 0 ? double.infinity : a.latencyMs;
        final bv = b.latencyMs < 0 ? double.infinity : b.latencyMs;
        return av.compareTo(bv);
      });
    }
    return list;
  }

  @override
  Widget build(BuildContext context) {
    final okCount = _results
        .where((r) => r.status == SiteStatus.success)
        .length;
    final restrictedCount = _results
        .where((r) => r.status == SiteStatus.restricted)
        .length;
    final failedCount = _results
        .where((r) => r.status == SiteStatus.failed)
        .length;
    final visible = _visibleResults;

    return ListView(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      children: [
        EntranceAnimation(
          child: NeuCard(
            borderRadius: 18,
            glowColor: kCyan,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Row(
                  children: [
                    Icon(Icons.verified_user_rounded, color: kCyan, size: 22),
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
                  !widget.ipKnown
                      ? 'در حال شناسایی آی‌پی...'
                      : widget.isIranIp
                      ? 'آی‌پی شناسایی‌شده: ${widget.country} (اینترنت ایران) - تست سایت‌ها و سرویس‌های داخلی'
                      : 'آی‌پی شناسایی‌شده: ${widget.country} (خارج از ایران / فیلترشکن فعال) - شامل بررسی یوتیوب، جمینای، چت‌جی‌پی‌تی و...',
                  style: const TextStyle(color: Colors.white70, fontSize: 12),
                ),
                const SizedBox(height: 12),
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: Colors.amber.withValues(alpha: 0.08),
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(
                      color: Colors.amber.withValues(alpha: 0.3),
                    ),
                  ),
                  child: const Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Icon(
                        Icons.info_outline_rounded,
                        color: Colors.amber,
                        size: 18,
                      ),
                      SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          'نکته مهم: برخی سایت‌ها ممکنه پینگ یا پاسخ HTTP بدهند ولی تحریم باشند. اما ۴۰۳ همیشه به معنای تحریم نیست! سایت‌های داخلی مثل Soft98 در مرورگر باز می‌شوند ولی به درخواست غیرمرورگر اپ خطای ۴۰۳ امنیتی (فایروال ضدربات) می‌دهند. همچنین اگر فیلترشکن روشن باشد، سایت‌های ایرانی ممکنه به دلیل آی‌پی خارجی درخواست را مسدود کنند؛ برای بررسی سایت‌های داخلی، فیلترشکن را خاموش کنید. زمان نشان‌داده‌شده تا دریافت پاسخ سرور است.',
                          style: TextStyle(
                            color: Colors.amberAccent,
                            fontSize: 11.5,
                            height: 1.6,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Transform.scale(
                      scale: 0.85,
                      child: Switch(
                        value: includeInternational,
                        activeTrackColor: kCyan,
                        onChanged: (val) {
                          setState(() {
                            includeInternational = val;
                            _userToggledInternational = true;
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
                    IconButton(
                      icon: Icon(
                        Icons.sort_rounded,
                        color: _sortByLatency ? kCyan : Colors.white54,
                      ),
                      tooltip: 'مرتب‌سازی بر اساس سرعت پاسخ',
                      onPressed: () =>
                          setState(() => _sortByLatency = !_sortByLatency),
                    ),
                    IconButton(
                      icon: const Icon(
                        Icons.content_copy_rounded,
                        color: Colors.white54,
                        size: 20,
                      ),
                      tooltip: 'کپی گزارش',
                      onPressed: _results.isEmpty ? null : _copyReport,
                    ),
                    IconButton(
                      icon: isTesting
                          ? const SizedBox(
                              width: 18,
                              height: 18,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: kCyan,
                              ),
                            )
                          : const Icon(Icons.refresh_rounded, color: kCyan),
                      tooltip: 'تست دوباره همه',
                      onPressed: isTesting ? null : _runAllSiteTests,
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: _customController,
                        textDirection: TextDirection.ltr,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 12,
                        ),
                        onSubmitted: (_) => _addCustomSite(),
                        decoration: const InputDecoration(
                          hintText: 'مثلاً example.com',
                          hintStyle: TextStyle(
                            color: Colors.white38,
                            fontSize: 11,
                          ),
                          isDense: true,
                          contentPadding: EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 10,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    IconButton(
                      icon: const Icon(
                        Icons.playlist_add_check_circle_rounded,
                        color: kCyan,
                        size: 26,
                      ),
                      tooltip: 'افزودن و تست دامنه (ذخیره می‌شود)',
                      onPressed: _addCustomSite,
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 14),
        if (_results.isNotEmpty) ...[
          Row(
            children: [
              _summaryChip('باز می‌شود', okCount, kGreen),
              const SizedBox(width: 8),
              _summaryChip('محدود', restrictedCount, const Color(0xFFFF7043)),
              const SizedBox(width: 8),
              _summaryChip('ناموفق', failedCount, kRed),
              const Spacer(),
              if (failedCount + restrictedCount > 0)
                TextButton.icon(
                  onPressed: isTesting ? null : _retryFailed,
                  icon: const Icon(Icons.replay_rounded, size: 16),
                  label: const Text('تلاش مجدد ناموفق‌ها'),
                ),
            ],
          ),
          const SizedBox(height: 12),
        ],
        for (var i = 0; i < visible.length; i++)
          EntranceAnimation(index: i, child: _buildSiteResultTile(visible[i])),
        const SizedBox(height: 18),
        Center(
          child: NeuButton(
            onPressed: isTesting ? null : _runAllSiteTests,
            isLoading: isTesting,
            loadingText: 'در حال بررسی...',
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

  Widget _summaryChip(String label, int count, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: color.withValues(alpha: 0.35)),
      ),
      child: Text(
        '$label: $count',
        style: TextStyle(
          color: color,
          fontSize: 11.5,
          fontWeight: FontWeight.bold,
        ),
      ),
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
      case SiteStatus.success:
        badgeColor = kGreen;
        statusText = '${item.latencyMs.toStringAsFixed(0)} ms (باز می‌شود 🟢)';
        statusIcon = Icons.check_circle_rounded;
      case SiteStatus.warning:
        badgeColor = kAmber;
        statusText = item.statusCode != null
            ? 'خطای ${item.statusCode} 🟡'
            : '${item.latencyMs.toStringAsFixed(0)} ms (کند 🟡)';
        statusIcon = Icons.warning_rounded;
      case SiteStatus.restricted:
        if (!item.site.isInternational) {
          badgeColor = kAmber;
          statusText = '۴۰۳ امنیتی/ضدربات';
          statusIcon = Icons.shield_outlined;
        } else {
          badgeColor = const Color(0xFFFF7043);
          statusText = 'احتمال تحریم (${item.statusCode ?? 403}) 🟠';
          statusIcon = Icons.gpp_maybe_rounded;
        }
      case SiteStatus.failed:
        badgeColor = kRed;
        statusText = item.detail ?? 'بی‌پاسخ 🔴';
        statusIcon = Icons.cancel_rounded;
      case SiteStatus.idle:
        badgeColor = Colors.grey;
        statusText = 'آماده';
        statusIcon = Icons.hourglass_empty_rounded;
    }

    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: NeuCard(
        borderRadius: 14,
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        glowColor: item.status == SiteStatus.success ? badgeColor : null,
        child: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(9),
              decoration: BoxDecoration(
                color: badgeColor.withValues(alpha: 0.15),
                shape: BoxShape.circle,
              ),
              child: item.status == SiteStatus.testing
                  ? SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: badgeColor,
                      ),
                    )
                  : Icon(item.site.icon, color: badgeColor, size: 20),
            ),
            const SizedBox(width: 10),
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
                            horizontal: 5,
                            vertical: 1.5,
                          ),
                          decoration: BoxDecoration(
                            color: Colors.purple.withValues(alpha: 0.3),
                            borderRadius: BorderRadius.circular(5),
                            border: Border.all(
                              color: Colors.purpleAccent.withValues(alpha: 0.4),
                            ),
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
            const SizedBox(width: 6),
            Container(
              constraints: const BoxConstraints(maxWidth: 132),
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
              decoration: BoxDecoration(
                color: badgeColor.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: badgeColor.withValues(alpha: 0.3)),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(statusIcon, color: badgeColor, size: 14),
                  const SizedBox(width: 4),
                  Flexible(
                    child: Text(
                      statusText,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: badgeColor,
                        fontWeight: FontWeight.bold,
                        fontSize: 11,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            IconButton(
              visualDensity: VisualDensity.compact,
              constraints: const BoxConstraints(minWidth: 32, minHeight: 32),
              padding: EdgeInsets.zero,
              icon: const Icon(
                Icons.open_in_browser_rounded,
                color: kCyan,
                size: 20,
              ),
              tooltip: 'باز کردن در مرورگر',
              onPressed: () => _openInBrowser(item.site),
            ),
            if (item.site.isCustom)
              IconButton(
                visualDensity: VisualDensity.compact,
                constraints: const BoxConstraints(minWidth: 32, minHeight: 32),
                padding: EdgeInsets.zero,
                icon: const Icon(
                  Icons.delete_outline_rounded,
                  color: Colors.white38,
                  size: 18,
                ),
                tooltip: 'حذف سایت سفارشی',
                onPressed: () => _removeCustomSite(item.site),
              ),
          ],
        ),
      ),
    );
  }
}
