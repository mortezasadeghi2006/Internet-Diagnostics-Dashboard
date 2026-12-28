import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../constants.dart';
import '../core/formatters.dart';
import '../models/download_task.dart';
import '../services/download_service.dart';
import '../widgets/entrance_animation.dart';
import '../widgets/neu_button.dart';
import '../widgets/neu_card.dart';

/// صفحه دانلود منیجر؛ موتور دانلود در DownloadService است و این صفحه
/// فقط رابط کاربری و وضعیت فرم را نگه می‌دارد.
class DownloadManagerScreen extends StatefulWidget {
  const DownloadManagerScreen({super.key});

  @override
  State<DownloadManagerScreen> createState() => _DownloadManagerScreenState();
}

class _DownloadManagerScreenState extends State<DownloadManagerScreen> {
  final _service = DownloadService();
  final TextEditingController _urlController = TextEditingController();
  final TextEditingController _nameController = TextEditingController();

  ScheduleMode _scheduleMode = ScheduleMode.now;
  int _selectedDelayMinutes = 15;
  TimeOfDay _selectedClockTime = const TimeOfDay(hour: 4, minute: 0);
  String? _urlError;

  @override
  void initState() {
    super.initState();
    _service.onChanged = () {
      if (mounted) setState(() {});
    };
    _service.init();
  }

  @override
  void dispose() {
    _service.dispose();
    _urlController.dispose();
    _nameController.dispose();
    super.dispose();
  }

  DateTime _computeStartAt() {
    final now = DateTime.now();
    switch (_scheduleMode) {
      case ScheduleMode.now:
        return now;
      case ScheduleMode.delay:
        return now.add(Duration(minutes: _selectedDelayMinutes));
      case ScheduleMode.clockTime:
        var target = DateTime(
          now.year,
          now.month,
          now.day,
          _selectedClockTime.hour,
          _selectedClockTime.minute,
        );
        if (!target.isAfter(now)) {
          target = target.add(const Duration(days: 1));
        }
        return target;
    }
  }

  void _addTask() {
    final rawUrl = _urlController.text.trim();
    final uri = Uri.tryParse(rawUrl);
    if (uri == null ||
        (uri.scheme != 'http' && uri.scheme != 'https') ||
        uri.host.isEmpty) {
      setState(
        () => _urlError =
            'لینک معتبر نیست. لینک باید با http:// یا https:// شروع شود.',
      );
      return;
    }
    final task = DownloadTask(
      id: DateTime.now().microsecondsSinceEpoch.toString(),
      url: rawUrl,
      customName: _nameController.text.trim(),
      fileName: DownloadService.deriveFileName(uri, _nameController.text),
      startAt: _computeStartAt(),
    );
    setState(() {
      _urlError = null;
      _urlController.clear();
      _nameController.clear();
    });
    _service.addTask(task);
  }

  Future<void> _pickClockTime() async {
    final picked = await showTimePicker(
      context: context,
      initialTime: _selectedClockTime,
    );
    if (picked != null && mounted) {
      setState(() => _selectedClockTime = picked);
    }
  }

  Future<void> _openFile(DownloadTask task) async {
    if (task.savePath == null) return;
    final path = task.savePath!;
    try {
      if (Platform.isWindows) {
        await Process.run('explorer', ['/select,$path']);
        return;
      } else if (Platform.isMacOS) {
        await Process.run('open', ['-R', path]);
        return;
      } else if (Platform.isLinux) {
        await Process.run('xdg-open', [File(path).parent.path]);
        return;
      }
    } catch (_) {}

    await Clipboard.setData(ClipboardData(text: path));
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('مسیر فایل کپی شد:\n$path'),
        duration: const Duration(seconds: 4),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final tasks = _service.tasks;
    return ListView(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      children: [
        EntranceAnimation(child: _buildAddCard()),
        const SizedBox(height: 10),
        NeuCard(
          borderRadius: 14,
          padding: const EdgeInsets.all(12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Row(
                children: [
                  Icon(
                    Icons.schedule_send_rounded,
                    color: Colors.amber,
                    size: 18,
                  ),
                  SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      'وظیفه‌ها ذخیره می‌شوند و بعد از باز شدن دوباره اپ برمی‌گردند؛ '
                      'اما برای شروع تایمر و ادامه دانلود، خود اپ باید باز باشد '
                      '(بدون پکیج اضافه اجرای پس‌زمینه ممکن نیست). '
                      'حداکثر ۲ دانلود هم‌زمان انجام می‌شود و بقیه در صف می‌مانند.',
                      style: TextStyle(
                        color: Colors.white70,
                        fontSize: 11,
                        height: 1.6,
                      ),
                    ),
                  ),
                ],
              ),
              if (_service.saveDirLabel != null) ...[
                const SizedBox(height: 6),
                SelectableText(
                  'پوشه ذخیره: ${_service.saveDirLabel}',
                  textDirection: TextDirection.ltr,
                  style: const TextStyle(color: Colors.white38, fontSize: 10),
                ),
              ],
            ],
          ),
        ),
        const SizedBox(height: 14),
        if (tasks.isEmpty)
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 24),
            child: Column(
              children: [
                Icon(Icons.inbox_rounded, color: Colors.white24, size: 48),
                SizedBox(height: 10),
                Text(
                  'هنوز لینکی اضافه نکردی',
                  style: TextStyle(color: Colors.white38, fontSize: 13),
                ),
              ],
            ),
          )
        else
          for (var i = 0; i < tasks.length; i++)
            EntranceAnimation(index: i, child: _buildTaskCard(tasks[i])),
        const SizedBox(height: 24),
      ],
    );
  }

  Widget _buildAddCard() {
    return NeuCard(
      borderRadius: 18,
      glowColor: kCyan,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Row(
            children: [
              Icon(Icons.download_for_offline_rounded, color: kCyan, size: 22),
              SizedBox(width: 8),
              Expanded(
                child: Text(
                  'دانلود لینک مستقیم با زمان‌بندی',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 15,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _urlController,
            textDirection: TextDirection.ltr,
            keyboardType: TextInputType.url,
            style: const TextStyle(color: Colors.white, fontSize: 13),
            decoration: InputDecoration(
              hintText: 'https://example.com/file.zip',
              labelText: 'لینک فایل قابل دانلود',
              errorText: _urlError,
              suffixIcon: IconButton(
                icon: const Icon(Icons.paste_rounded, color: kCyan, size: 20),
                tooltip: 'الصاق لینک',
                onPressed: () async {
                  final data = await Clipboard.getData(Clipboard.kTextPlain);
                  if (data?.text != null) {
                    _urlController.text = data!.text!.trim();
                  }
                },
              ),
            ),
          ),
          const SizedBox(height: 10),
          TextField(
            controller: _nameController,
            textDirection: TextDirection.ltr,
            style: const TextStyle(color: Colors.white, fontSize: 13),
            decoration: const InputDecoration(
              hintText: 'نام فایل (اختیاری — خودکار از لینک خوانده می‌شود)',
              hintStyle: TextStyle(color: Colors.white38, fontSize: 11),
            ),
          ),
          const SizedBox(height: 14),
          const Text(
            'زمان شروع دانلود:',
            style: TextStyle(color: Colors.white70, fontSize: 13),
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              _scheduleChip(ScheduleMode.now, 'فوری'),
              _scheduleChip(ScheduleMode.delay, 'با تأخیر'),
              _scheduleChip(ScheduleMode.clockTime, 'ساعت مشخص'),
            ],
          ),
          if (_scheduleMode == ScheduleMode.delay) ...[
            const SizedBox(height: 10),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [5, 15, 30, 60, 120].map((mins) {
                final selected = _selectedDelayMinutes == mins;
                return ChoiceChip(
                  label: Text('$mins دقیقه'),
                  selected: selected,
                  onSelected: (_) =>
                      setState(() => _selectedDelayMinutes = mins),
                  selectedColor: kCyan.withValues(alpha: 0.2),
                  labelStyle: TextStyle(
                    color: selected ? kCyan : Colors.white60,
                    fontSize: 12,
                  ),
                );
              }).toList(),
            ),
          ],
          if (_scheduleMode == ScheduleMode.clockTime) ...[
            const SizedBox(height: 10),
            Row(
              children: [
                OutlinedButton.icon(
                  onPressed: _pickClockTime,
                  icon: const Icon(
                    Icons.access_time_rounded,
                    color: kCyan,
                    size: 18,
                  ),
                  label: Text(
                    _selectedClockTime.format(context),
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 15,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  style: OutlinedButton.styleFrom(
                    side: const BorderSide(color: kCyan),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    clockLabel(_computeStartAt()),
                    style: const TextStyle(color: Colors.white54, fontSize: 12),
                  ),
                ),
              ],
            ),
          ],
          const SizedBox(height: 16),
          Center(
            child: NeuButton(
              onPressed: _addTask,
              child: const FittedBox(
                fit: BoxFit.scaleDown,
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      Icons.add_link_rounded,
                      color: Colors.black87,
                      size: 22,
                    ),
                    SizedBox(width: 6),
                    Text(
                      'افزودن به لیست دانلود',
                      style: TextStyle(
                        color: Colors.black87,
                        fontWeight: FontWeight.bold,
                        fontSize: 14,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _scheduleChip(ScheduleMode mode, String label) {
    final selected = _scheduleMode == mode;
    return ChoiceChip(
      label: Text(label),
      selected: selected,
      onSelected: (_) => setState(() => _scheduleMode = mode),
      selectedColor: kCyan.withValues(alpha: 0.25),
      labelStyle: TextStyle(
        color: selected ? kCyan : Colors.white70,
        fontSize: 12,
      ),
    );
  }

  Widget _buildTaskCard(DownloadTask task) {
    final (statusColor, statusIcon) = switch (task.status) {
      DownloadStatus.scheduled => (kAmber, Icons.hourglass_top_rounded),
      DownloadStatus.queued => (Colors.white54, Icons.queue_rounded),
      DownloadStatus.downloading => (kCyan, Icons.downloading_rounded),
      DownloadStatus.paused => (kAmber, Icons.pause_circle_rounded),
      DownloadStatus.completed => (kGreen, Icons.check_circle_rounded),
      DownloadStatus.cancelled => (Colors.white54, Icons.cancel_rounded),
      DownloadStatus.failed => (kRed, Icons.error_outline_rounded),
    };
    final progress = task.progress;

    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: NeuCard(
        borderRadius: 14,
        padding: const EdgeInsets.all(12),
        glowColor: task.status == DownloadStatus.downloading
            ? statusColor
            : null,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(statusIcon, color: statusColor, size: 20),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    task.fileName,
                    textDirection: TextDirection.ltr,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 13,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
                const SizedBox(width: 6),
                IconButton(
                  visualDensity: VisualDensity.compact,
                  icon: const Icon(
                    Icons.delete_outline_rounded,
                    color: Colors.white38,
                    size: 20,
                  ),
                  tooltip: 'حذف وظیفه',
                  onPressed: task.status == DownloadStatus.downloading
                      ? null
                      : () => _service.removeTask(task),
                ),
              ],
            ),
            const SizedBox(height: 4),
            Text(
              task.url,
              textDirection: TextDirection.ltr,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(color: Colors.white38, fontSize: 10),
            ),
            const SizedBox(height: 8),
            ..._statusWidgets(task, statusColor, progress),
            const SizedBox(height: 8),
            Wrap(spacing: 8, runSpacing: 4, children: _actionChips(task)),
            if (task.savePath != null &&
                task.status == DownloadStatus.completed)
              Padding(
                padding: const EdgeInsets.only(top: 4),
                child: SelectableText(
                  task.savePath!,
                  textDirection: TextDirection.ltr,
                  style: const TextStyle(color: Colors.white30, fontSize: 9),
                ),
              ),
          ],
        ),
      ),
    );
  }

  List<Widget> _statusWidgets(
    DownloadTask task,
    Color statusColor,
    double? progress,
  ) {
    switch (task.status) {
      case DownloadStatus.scheduled:
        return [
          Text(
            'زمان‌بندی‌شده برای ${clockLabel(task.startAt)} — '
            'شروع در ${formatDuration(task.startAt.difference(DateTime.now()))}',
            style: TextStyle(color: statusColor, fontSize: 12),
          ),
        ];
      case DownloadStatus.queued:
        return [
          Text(
            'در صف انتظار (حداکثر ${DownloadService.maxConcurrent} دانلود هم‌زمان)',
            style: TextStyle(color: statusColor, fontSize: 12),
          ),
        ];
      case DownloadStatus.downloading:
      case DownloadStatus.paused:
        final eta = task.eta;
        return [
          ClipRRect(
            borderRadius: BorderRadius.circular(6),
            child: LinearProgressIndicator(
              value: progress,
              backgroundColor: Colors.white10,
              color: statusColor,
              minHeight: 7,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            task.totalBytes > 0
                ? '${((progress ?? 0) * 100).toStringAsFixed(1)}% — '
                      '${formatBytes(task.receivedBytes)} از ${formatBytes(task.totalBytes)}'
                : '${formatBytes(task.receivedBytes)} دریافت شد',
            style: const TextStyle(color: Colors.white70, fontSize: 11),
          ),
          const SizedBox(height: 2),
          Text(
            task.status == DownloadStatus.paused
                ? 'متوقف شده؛ با «ادامه» از همان‌جا ادامه پیدا می‌کند.'
                : 'سرعت لحظه‌ای: ${formatSpeedBps(task.speedBps)}'
                      '${eta != null ? ' • باقی‌مانده تقریبی: ${formatDuration(eta)}' : ''}',
            style: const TextStyle(color: kCyan, fontSize: 11),
          ),
        ];
      case DownloadStatus.completed:
        return [
          Text(
            'دانلود کامل شد • ${formatBytes(task.receivedBytes)}',
            style: TextStyle(color: statusColor, fontSize: 12),
          ),
        ];
      case DownloadStatus.failed:
        return [
          Text(
            'خطا: ${task.errorMessage ?? 'نامشخص'}',
            maxLines: 3,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(color: statusColor, fontSize: 11),
          ),
        ];
      case DownloadStatus.cancelled:
        return [
          const Text(
            'دانلود لغو شد',
            style: TextStyle(color: Colors.white54, fontSize: 12),
          ),
        ];
    }
  }

  List<Widget> _actionChips(DownloadTask task) {
    switch (task.status) {
      case DownloadStatus.scheduled:
        return [
          _smallAction('شروع الان', kCyan, () => _service.startNow(task)),
          _smallAction(
            'لغو تایمر',
            Colors.white70,
            () => _service.cancelTask(task),
          ),
        ];
      case DownloadStatus.queued:
        return [
          _smallAction(
            'لغو',
            const Color(0xFFFF5252),
            () => _service.cancelTask(task),
          ),
        ];
      case DownloadStatus.downloading:
        return [
          _smallAction('توقف موقت', kAmber, () => _service.pauseTask(task)),
          _smallAction(
            'لغو کامل',
            const Color(0xFFFF5252),
            () => _service.cancelTask(task),
          ),
        ];
      case DownloadStatus.paused:
        return [
          _smallAction('ادامه دانلود', kCyan, () => _service.startNow(task)),
          _smallAction(
            'لغو کامل',
            const Color(0xFFFF5252),
            () => _service.cancelTask(task),
          ),
        ];
      case DownloadStatus.completed:
        return [
          _smallAction(
            Platform.isAndroid ? 'نمایش مسیر فایل' : 'نمایش در پوشه',
            kGreen,
            () => _openFile(task),
          ),
        ];
      case DownloadStatus.failed:
        return [
          _smallAction(
            task.receivedBytes > 0 ? 'ادامه دانلود' : 'تلاش مجدد',
            kCyan,
            () => _service.startNow(task),
          ),
          _smallAction(
            'لغو و حذف فایل موقت',
            Colors.white70,
            () => _service.cancelTask(task),
          ),
        ];
      case DownloadStatus.cancelled:
        return [
          _smallAction('تلاش مجدد', kCyan, () => _service.startNow(task)),
        ];
    }
  }

  Widget _smallAction(String label, Color color, VoidCallback onTap) {
    return ActionChip(
      label: Text(label, style: TextStyle(color: color, fontSize: 11)),
      backgroundColor: color.withValues(alpha: 0.12),
      side: BorderSide(color: color.withValues(alpha: 0.35)),
      onPressed: onTap,
    );
  }
}
