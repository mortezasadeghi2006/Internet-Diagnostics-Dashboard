import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../constants.dart';
import '../core/cancellation.dart';
import '../core/speed_math.dart';
import '../models/speed_model.dart';
import '../models/speed_result.dart';
import '../services/speed_test_service.dart';
import '../services/storage_service.dart';
import '../widgets/entrance_animation.dart';
import '../widgets/liquid_speedometer.dart';
import '../widgets/metric_card.dart';
import '../widgets/neu_button.dart';
import '../widgets/neu_card.dart';
import '../widgets/speed_chart.dart';

class SpeedTestScreen extends StatefulWidget {
  final String ip;
  final String country;
  final bool ipLoading;
  final bool ipError;
  final VoidCallback onRefreshIp;

  const SpeedTestScreen({
    super.key,
    required this.ip,
    required this.country,
    required this.onRefreshIp,
    this.ipLoading = false,
    this.ipError = false,
  });

  @override
  State<SpeedTestScreen> createState() => _SpeedTestScreenState();
}

class _SpeedTestScreenState extends State<SpeedTestScreen> {
  final _service = SpeedTestService();

  double? ping, jitter, down, up, loadedPing;
  double currentGaugeSpeed = 0;
  double lossPercent = 0;
  bool busy = false;
  bool testingUpload = false;
  ServerMode _serverMode = ServerMode.auto;
  String _activeServerLabel = 'هنوز انتخاب نشده';
  String statusMessage = 'برای شروع دکمه زیر را فشار دهید';
  QualityGrade? _grade;

  final List<SpeedPoint> _chartPoints = [];
  List<SpeedResult> _history = [];
  CancellationToken? _token;

  @override
  void initState() {
    super.initState();
    _loadHistory();
  }

  @override
  void dispose() {
    // لغو تست در حال اجرا تا کارگرها و تایمرها بعد از بستن صفحه نمانند
    _token?.cancel();
    super.dispose();
  }

  Future<void> _loadHistory() async {
    final saved = await StorageService.readList('speed_history');
    if (!mounted) return;
    setState(() {
      _history = saved.map(SpeedResult.fromJson).toList();
    });
  }

  Future<void> _saveToHistory(SpeedResult result) async {
    _history = [result, ..._history].take(20).toList();
    await StorageService.writeList(
      'speed_history',
      _history.map((r) => r.toJson()).toList(),
    );
    if (mounted) setState(() {});
  }

  void _onProgress(double instantMbps, double elapsedSec, bool isUpload) {
    if (!mounted) return;
    setState(() {
      currentGaugeSpeed = instantMbps;
      _chartPoints.add(SpeedPoint(elapsedSec, instantMbps, isUpload));
      // حداکثر حدود ۱۲ ثانیه نقطه با گام ۱۰۰ میلی‌ثانیه‌ای
      if (_chartPoints.length > 130) {
        _chartPoints.removeRange(0, _chartPoints.length - 130);
      }
    });
  }

  void _cancelTest() {
    _token?.cancel();
    if (mounted) {
      setState(() => statusMessage = 'تست لغو شد.');
    }
  }

  Future<void> _runSpeedTest() async {
    if (busy) return;
    final token = CancellationToken();
    _token = token;
    widget.onRefreshIp();

    setState(() {
      busy = true;
      testingUpload = false;
      ping = jitter = down = up = loadedPing = null;
      lossPercent = 0;
      currentGaugeSpeed = 0;
      _grade = null;
      _activeServerLabel = 'در حال جستجوی سرور...';
      _chartPoints.clear();
      statusMessage = 'در حال یافتن سرورهای تست (Speedtest/Ookla)...';
    });

    try {
      final sources = await _service.resolveSources(_serverMode, token);
      if (!mounted) return;
      if (sources.isEmpty) {
        setState(() {
          _activeServerLabel = 'ناموفق';
          statusMessage = 'هیچ سرور تستی پاسخ نداد. اتصال اینترنت یا تنظیمات VPN را بررسی کنید.';
        });
        return;
      }

      var completed = false;
      final attemptCount = sources.length < 3 ? sources.length : 3;

      for (var i = 0; i < attemptCount; i++) {
        if (token.isCancelled) throw const CancelledException();
        final src = sources[i];
        setState(() {
          _activeServerLabel = src.label;
          testingUpload = false;
          currentGaugeSpeed = 0;
          _chartPoints.clear();
          statusMessage = i == 0
              ? 'در حال سنجش پینگ و جیتر...'
              : 'سرور قبلی پاسخ نداد؛ تلاش با سرور جایگزین (${i + 1})...';
        });

        final pingResult = await _service.measurePing(src, token);
        if (!mounted) return;
        if (pingResult == null) continue;
        setState(() {
          ping = pingResult.medianMs;
          jitter = pingResult.jitterMs;
          lossPercent = pingResult.lossPercent;
          statusMessage = 'در حال تست سرعت دانلود...';
        });

        final download = await _service.measureDownload(
          src,
          token,
          onProgress: (mbps, sec) => _onProgress(mbps, sec, false),
        );
        if (!mounted) return;
        if (download.mbps <= 0) {
          setState(() {
            down = null;
            currentGaugeSpeed = 0;
            statusMessage =
                'دانلود از این سرور ناکام ماند؛ تلاش با سرور بعدی...';
          });
          continue;
        }
        setState(() {
          down = download.mbps;
          loadedPing = download.loadedPingMs;
          currentGaugeSpeed = download.mbps;
          statusMessage = 'در حال تست سرعت آپلود...';
          testingUpload = true;
          _chartPoints.clear();
        });

        final uploadMbps = await _service.measureUpload(
          src,
          token,
          onProgress: (mbps, sec) => _onProgress(mbps, sec, true),
        );
        if (!mounted) return;

        final result = SpeedResult(
          at: DateTime.now(),
          serverLabel: src.label,
          pingMs: ping,
          jitterMs: jitter,
          downloadMbps: down,
          uploadMbps: uploadMbps > 0 ? uploadMbps : null,
          lossPercent: lossPercent,
          loadedPingMs: loadedPing,
        );
        setState(() {
          up = result.uploadMbps;
          currentGaugeSpeed = uploadMbps > 0 ? uploadMbps : 0;
          testingUpload = false;
          _grade = gradeConnection(
            downloadMbps: down ?? 0,
            uploadMbps: uploadMbps,
            pingMs: ping ?? 0,
            jitterMs: jitter ?? 0,
            loss: lossPercent,
            loadedPingMs: loadedPing,
          );
          statusMessage = uploadMbps > 0
              ? 'کیفیت شبکه: ${_grade!.label} ${_grade!.emoji}'
              : 'آپلود از این سرور تکمیل نشد؛ سرعت دانلود ثبت شد.';
        });
        await _saveToHistory(result);
        completed = true;
        break;
      }

      if (!completed && mounted && !token.isCancelled) {
        setState(() {
          statusMessage = 'هیچ‌کدام از سرورهای انتخابی به دانلود پاسخ ندادند. حالت سرور یا وضعیت VPN را تغییر دهید.';
        });
      }
    } on CancelledException {
      if (mounted) {
        setState(() {
          statusMessage = 'تست لغو شد.';
          currentGaugeSpeed = 0;
          testingUpload = false;
        });
      }
    } catch (_) {
      if (!mounted) return;
      setState(() {
        statusMessage = 'تست ناقص ماند (اختلال شبکه). مقادیر واقعی گرفته‌شده نمایش داده شد.';
      });
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
      children: [
        EntranceAnimation(index: 0, child: _buildIpCard()),
        const SizedBox(height: 14),
        EntranceAnimation(index: 1, child: _buildServerCard()),
        const SizedBox(height: 10),
        LiquidSpeedometer(
          speed: currentGaugeSpeed,
          isUpload: testingUpload,
          isTesting: busy,
        ),
        const SizedBox(height: 12),
        if (_chartPoints.isNotEmpty) ...[
          NeuCard(
            borderRadius: 16,
            padding: const EdgeInsets.all(14),
            glowColor: testingUpload ? kPink : kCyan,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      testingUpload
                          ? 'نمودار زنده آپلود (Mbps)'
                          : 'نمودار زنده دانلود (Mbps)',
                      style: TextStyle(
                        color: testingUpload ? kPink : kCyan,
                        fontWeight: FontWeight.bold,
                        fontSize: 13,
                      ),
                    ),
                    Icon(
                      testingUpload
                          ? Icons.upload_rounded
                          : Icons.download_rounded,
                      color: testingUpload ? kPink : kCyan,
                      size: 18,
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                SizedBox(
                  height: 100,
                  width: double.infinity,
                  child: CustomPaint(
                    painter: SpeedChartPainter(
                      points: List.of(_chartPoints),
                      isUpload: testingUpload,
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
        ],
        Row(
          children: [
            Expanded(
              child: MetricCard(
                title: 'پینگ (Ping)',
                numericValue: ping,
                unit: 'ms',
                icon: Icons.network_ping_rounded,
                accentColor: kGreen,
                fractionDigits: 0,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: MetricCard(
                title: 'جیتر (Jitter)',
                numericValue: jitter,
                unit: 'ms',
                icon: Icons.stacked_line_chart_rounded,
                accentColor: kAmber,
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            Expanded(
              child: MetricCard(
                title: 'دانلود (Download)',
                numericValue: down,
                unit: 'Mbps',
                icon: Icons.download_rounded,
                accentColor: kCyan,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: MetricCard(
                title: 'آپلود (Upload)',
                numericValue: up,
                unit: 'Mbps',
                icon: Icons.upload_rounded,
                accentColor: kPink,
              ),
            ),
          ],
        ),
        if (loadedPing != null || lossPercent > 0) ...[
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: MetricCard(
                  title: 'پینگ زیر بار (بافربلوت)',
                  numericValue: loadedPing,
                  unit: 'ms',
                  icon: Icons.speed_rounded,
                  accentColor: const Color(0xFFB388FF),
                  fractionDigits: 0,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: MetricCard(
                  title: 'افت بسته (Loss)',
                  numericValue: lossPercent,
                  unit: '%',
                  icon: Icons.signal_wifi_bad_rounded,
                  accentColor: kRed,
                  fractionDigits: 0,
                ),
              ),
            ],
          ),
        ],
        if (_grade != null) ...[
          const SizedBox(height: 14),
          _buildGradeCard(_grade!),
        ],
        const SizedBox(height: 20),
        Center(
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 10),
            decoration: BoxDecoration(
              color: kCardColor,
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: Colors.white10),
            ),
            child: Text(
              statusMessage,
              textAlign: TextAlign.center,
              style: const TextStyle(
                color: Colors.white70,
                fontSize: 14,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ),
        const SizedBox(height: 10),
        const Padding(
          padding: EdgeInsets.symmetric(horizontal: 12),
          child: Text(
            'توجه: اگر فیلترشکن/VPN فعال باشد، سرعت و تأخیر مسیر شبکه فیلترشکن سنجیده می‌شود (نه سرعت مستقیم اپراتور).',
            textAlign: TextAlign.center,
            style: TextStyle(color: Colors.white38, fontSize: 11, height: 1.5),
          ),
        ),
        const SizedBox(height: 22),
        Center(
          child: busy
              ? NeuButton(
                  onPressed: _cancelTest,
                  gradientColors: const [kPink, Color(0xFFFF4B2B)],
                  child: const Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(Icons.stop_rounded, color: Colors.white, size: 24),
                      SizedBox(width: 8),
                      Text(
                        'لغو تست',
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 16,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ],
                  ),
                )
              : NeuButton(
                  onPressed: _runSpeedTest,
                  gradientColors: const [kCyan, Color(0xFF4FACFE)],
                  child: const Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        Icons.play_arrow_rounded,
                        color: Colors.black87,
                        size: 26,
                      ),
                      SizedBox(width: 8),
                      Text(
                        'شروع تست سرعت',
                        style: TextStyle(
                          color: Colors.black87,
                          fontSize: 17,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ],
                  ),
                ),
        ),
        if (_history.isNotEmpty) ...[
          const SizedBox(height: 26),
          _buildHistory(),
        ],
        const SizedBox(height: 24),
      ],
    );
  }

  Widget _buildIpCard() {
    return NeuCard(
      borderRadius: 16,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Flexible(
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: kCyan.withValues(alpha: 0.12),
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(
                    Icons.wifi_tethering_rounded,
                    color: kCyan,
                    size: 20,
                  ),
                ),
                const SizedBox(width: 10),
                Flexible(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'آدرس IP',
                        style: TextStyle(color: Colors.white54, fontSize: 11),
                      ),
                      Text(
                        widget.ipError ? 'نامشخص (خطای شبکه)' : widget.ip,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: widget.ipError ? kRed : Colors.white,
                          fontWeight: FontWeight.bold,
                          fontSize: 14,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Flexible(
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Flexible(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      const Text(
                        'موقعیت',
                        style: TextStyle(color: Colors.white54, fontSize: 11),
                      ),
                      Text(
                        widget.country,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.bold,
                          fontSize: 14,
                        ),
                      ),
                    ],
                  ),
                ),
                if (widget.ipLoading)
                  const Padding(
                    padding: EdgeInsets.all(10),
                    child: SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: kCyan,
                      ),
                    ),
                  )
                else
                  IconButton(
                    visualDensity: VisualDensity.compact,
                    icon: const Icon(
                      Icons.refresh_rounded,
                      color: Colors.white60,
                      size: 20,
                    ),
                    tooltip: 'به‌روزرسانی آی‌پی',
                    onPressed: widget.onRefreshIp,
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildServerCard() {
    return NeuCard(
      borderRadius: 14,
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.dns_rounded, color: kCyan, size: 16),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  'سرور تست: $_activeServerLabel',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(color: Colors.white70, fontSize: 11.5),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 6,
            children: [
              _modeChip(ServerMode.auto, 'خودکار'),
              _modeChip(ServerMode.iran, 'سرور ایران'),
              _modeChip(ServerMode.international, 'بین‌المللی'),
            ],
          ),
        ],
      ),
    );
  }

  Widget _modeChip(ServerMode mode, String label) {
    final selected = _serverMode == mode;
    return ChoiceChip(
      label: Text(
        label,
        style: TextStyle(
          fontSize: 11.5,
          color: selected ? kCyan : Colors.white70,
        ),
      ),
      selected: selected,
      onSelected: busy ? null : (_) => setState(() => _serverMode = mode),
      selectedColor: kCyan.withValues(alpha: 0.18),
      visualDensity: VisualDensity.compact,
    );
  }

  Widget _buildGradeCard(QualityGrade grade) {
    Widget suitability(String label, bool ok, IconData icon) {
      return Expanded(
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 6),
          decoration: BoxDecoration(
            color: (ok ? kGreen : kRed).withValues(alpha: 0.1),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: (ok ? kGreen : kRed).withValues(alpha: 0.35),
            ),
          ),
          child: Column(
            children: [
              Icon(icon, color: ok ? kGreen : kRed, size: 20),
              const SizedBox(height: 5),
              Text(
                label,
                style: const TextStyle(color: Colors.white70, fontSize: 11),
              ),
              Text(
                ok ? 'مناسب ✓' : 'نامناسب ✕',
                style: TextStyle(
                  color: ok ? kGreen : kRed,
                  fontSize: 11,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ],
          ),
        ),
      );
    }

    return EntranceAnimation(
      child: NeuCard(
        borderRadius: 16,
        glowColor: kGreen,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'کیفیت کلی: ${grade.label} ${grade.emoji}',
              style: const TextStyle(
                color: Colors.white,
                fontSize: 15,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              'بافربلوت: ${grade.bufferbloatLabel}',
              style: const TextStyle(color: Colors.white54, fontSize: 12),
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                suitability(
                  'گیمینگ',
                  grade.gaming,
                  Icons.sports_esports_rounded,
                ),
                const SizedBox(width: 8),
                suitability(
                  'استریم 4K',
                  grade.streaming4k,
                  Icons.movie_rounded,
                ),
                const SizedBox(width: 8),
                suitability(
                  'تماس تصویری',
                  grade.videoCall,
                  Icons.video_call_rounded,
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildHistory() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            const Text(
              'تاریخچه تست‌ها',
              style: TextStyle(
                color: Colors.white,
                fontSize: 15,
                fontWeight: FontWeight.bold,
              ),
            ),
            TextButton.icon(
              onPressed: () async {
                setState(() => _history = []);
                await StorageService.writeList('speed_history', []);
              },
              icon: const Icon(Icons.delete_sweep_rounded, size: 17),
              label: const Text('پاک کردن'),
            ),
          ],
        ),
        const SizedBox(height: 6),
        for (var i = 0; i < _history.length; i++)
          EntranceAnimation(
            index: i,
            child: Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: NeuCard(
                borderRadius: 14,
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 10,
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            '⬇ ${_history[i].downloadMbps?.toStringAsFixed(1) ?? '-'}  '
                            '⬆ ${_history[i].uploadMbps?.toStringAsFixed(1) ?? '-'} Mbps  •  '
                            'پینگ ${_history[i].pingMs?.toStringAsFixed(0) ?? '-'} ms',
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 12.5,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          const SizedBox(height: 3),
                          Text(
                            '${_history[i].serverLabel} • '
                            '${_history[i].at.month}/${_history[i].at.day} '
                            '${_history[i].at.hour.toString().padLeft(2, '0')}:'
                            '${_history[i].at.minute.toString().padLeft(2, '0')}',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              color: Colors.white38,
                              fontSize: 11,
                            ),
                          ),
                        ],
                      ),
                    ),
                    IconButton(
                      visualDensity: VisualDensity.compact,
                      icon: const Icon(
                        Icons.copy_rounded,
                        color: Colors.white38,
                        size: 18,
                      ),
                      tooltip: 'کپی خلاصه',
                      onPressed: () async {
                        await Clipboard.setData(
                          ClipboardData(text: _history[i].summaryText()),
                        );
                        if (mounted) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(content: Text('خلاصه تست کپی شد')),
                          );
                        }
                      },
                    ),
                  ],
                ),
              ),
            ),
          ),
      ],
    );
  }
}
