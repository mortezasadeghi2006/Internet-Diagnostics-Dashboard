import 'dart:async';
import 'dart:io';

import 'package:path_provider/path_provider.dart';

import '../core/speed_math.dart';
import '../models/download_task.dart';
import 'storage_service.dart';

class _ActiveRun {
  HttpClient? client;
  IOSink? sink;
  bool pauseRequested = false;
  bool cancelRequested = false;
}

/// موتور دانلود منیجر: صف با حداکثر ۲ دانلود هم‌زمان، ادامه دانلود
/// (Resume) با هدر Range و فایل .part، سرعت لحظه‌ای پنجره لغزان،
/// بررسی سلامت حجم نهایی و ذخیره وظیفه‌ها برای بعد از ری‌استارت اپ.
class DownloadService {
  static const int maxConcurrent = 2;

  final List<DownloadTask> tasks = [];
  final Map<String, _ActiveRun> _active = {};
  Timer? _ticker;
  Future<Directory>? _dirFuture;

  /// صفحه با این کال‌بک از تغییرات باخبر می‌شود.
  void Function()? onChanged;

  String? saveDirLabel;

  Future<void> init() async {
    final saved = await StorageService.readList('downloads');
    tasks
      ..clear()
      ..addAll(saved.map(DownloadTask.fromJson));
    _ticker?.cancel();
    _ticker = Timer.periodic(const Duration(seconds: 1), (_) => _onTick());
    try {
      saveDirLabel = (await downloadDir()).path;
    } catch (_) {
      // هنگام دانلود واقعی دوباره تلاش می‌شود
    }
    _onTick();
    _notify();
  }

  void dispose() {
    _ticker?.cancel();
    for (final run in _active.values) {
      run.client?.close(force: true);
      run.sink?.close();
    }
  }

  void _notify() {
    onChanged?.call();
    unawaited(
      StorageService.writeList(
        'downloads',
        tasks.map((t) => t.toJson()).toList(),
      ),
    );
  }

  void _onTick() {
    final now = DateTime.now();
    var changed = false;
    for (final task in tasks) {
      if (task.status == DownloadStatus.scheduled &&
          !task.startAt.isAfter(now)) {
        task.status = DownloadStatus.queued;
        changed = true;
      }
    }
    _pumpQueue();
    if (changed) _notify();
    // برای شمارش معکوس تایمرها صفحه هر ثانیه تازه می‌شود
    onChanged?.call();
  }

  void addTask(DownloadTask task) {
    tasks.insert(0, task);
    if (!task.startAt.isAfter(DateTime.now())) {
      task.status = DownloadStatus.queued;
    }
    _notify();
    _pumpQueue();
  }

  void removeTask(DownloadTask task) {
    if (_active.containsKey(task.id)) return;
    tasks.remove(task);
    _notify();
  }

  void startNow(DownloadTask task) {
    if (_active.containsKey(task.id)) return;
    task.status = DownloadStatus.queued;
    task.errorMessage = null;
    _notify();
    _pumpQueue();
  }

  void pauseTask(DownloadTask task) {
    final run = _active[task.id];
    if (run != null) {
      // بستن کلاینت استریم را قطع می‌کند؛ وضعیت نهایی در _run تعیین می‌شود
      // تا سینک قبل از هر تصمیمی بسته شده باشد (رفع مسابقه نسخه قبلی).
      run.pauseRequested = true;
      run.client?.close(force: true);
    } else if (task.status == DownloadStatus.queued ||
        task.status == DownloadStatus.scheduled) {
      task.status = DownloadStatus.paused;
      _notify();
    }
  }

  void cancelTask(DownloadTask task) {
    final run = _active[task.id];
    if (run != null) {
      run.cancelRequested = true;
      run.client?.close(force: true);
    } else {
      task.status = DownloadStatus.cancelled;
      unawaited(_deletePart(task));
      _notify();
    }
  }

  void _pumpQueue() {
    while (_active.length < maxConcurrent) {
      final next = tasks.where((t) => t.status == DownloadStatus.queued);
      if (next.isEmpty) return;
      final task = next.last; // قدیمی‌ترین وظیفه در صف اول اجرا شود
      task.status = DownloadStatus.downloading;
      final run = _ActiveRun();
      _active[task.id] = run;
      _notify();
      unawaited(_run(task, run));
    }
  }

  Future<Directory> downloadDir() {
    _dirFuture ??= () async {
      Directory? base;
      if (Platform.isAndroid) {
        base = await getExternalStorageDirectory();
      } else {
        try {
          base = await getDownloadsDirectory();
        } catch (_) {
          base = null;
        }
      }
      base ??= await getApplicationDocumentsDirectory();
      final dir = Directory('${base.path}/IDD_Downloads');
      if (!await dir.exists()) {
        await dir.create(recursive: true);
      }
      return dir;
    }();
    return _dirFuture!;
  }

  Future<void> _deletePart(DownloadTask task) async {
    try {
      if (task.savePath == null) return;
      final part = File('${task.savePath}.part');
      if (await part.exists()) await part.delete();
    } catch (_) {}
  }

  Future<void> _run(DownloadTask task, _ActiveRun run) async {
    IOSink? sink;
    try {
      final dir = await downloadDir();
      final uri = Uri.parse(task.url);

      // مسیر نهایی و فایل موقت .part؛ ادامه دانلود روی همان .part انجام می‌شود
      if (task.savePath == null) {
        task.fileName = deriveFileName(uri, task.customName);
        task.savePath = await _uniquePath(dir, task.fileName);
      }
      var partFile = File('${task.savePath}.part');
      var existing = await partFile.exists() ? await partFile.length() : 0;
      task.receivedBytes = existing;
      task.speedBps = 0;
      task.errorMessage = null;
      _notify();

      final client = HttpClient()
        ..connectionTimeout = const Duration(seconds: 20);
      run.client = client;
      final req = await client.getUrl(uri).timeout(const Duration(seconds: 20));
      req.followRedirects = true;
      req.maxRedirects = 5;
      req.headers.set(
        'User-Agent',
        'Mozilla/5.0 (Linux; Android 14) AppleWebKit/537.36 '
            '(KHTML, like Gecko) Chrome/124.0 Mobile Safari/537.36',
      );
      if (existing > 0) {
        req.headers.set(HttpHeaders.rangeHeader, 'bytes=$existing-');
      }

      final res = await req.close().timeout(const Duration(seconds: 30));

      if (res.statusCode == 416 && existing > 0) {
        // سرور می‌گوید از این نقطه چیزی نیست؛ یعنی فایل کامل شده است
        await res.drain<void>().catchError((_) {});
        task.totalBytes = existing;
        await _finishComplete(task, partFile);
        return;
      }
      if (res.statusCode < 200 || res.statusCode >= 300) {
        await res.drain<void>().catchError((_) {});
        throw HttpException('سرور کد خطا داد: ${res.statusCode}');
      }

      final isResume = res.statusCode == 206 && existing > 0;
      if (!isResume) {
        // سرور Range را قبول نکرد؛ از اول شروع می‌کنیم
        existing = 0;
        task.receivedBytes = 0;
        // نام فایل از Content-Disposition اگر کاربر نامی نداده باشد
        final cdName = fileNameFromContentDisposition(
          res.headers.value('content-disposition'),
        );
        if (cdName != null && task.customName.trim().isEmpty) {
          task.fileName = cdName;
          task.savePath = await _uniquePath(dir, cdName);
          partFile = File('${task.savePath}.part');
        }
        task.totalBytes = res.contentLength;
      } else {
        final rangeTotal = _totalFromContentRange(
          res.headers.value(HttpHeaders.contentRangeHeader),
        );
        task.totalBytes =
            rangeTotal ??
            (res.contentLength > 0
                ? existing + res.contentLength
                : task.totalBytes);
      }
      _notify();

      sink = partFile.openWrite(
        mode: isResume ? FileMode.append : FileMode.write,
      );
      run.sink = sink;

      final sw = Stopwatch()..start();
      final samples = <ByteSample>[ByteSample(0, task.receivedBytes)];
      var lastUiMs = 0;

      await for (final chunk in res) {
        if (run.pauseRequested || run.cancelRequested) break;
        sink.add(chunk);
        task.receivedBytes += chunk.length;
        final nowMs = sw.elapsedMilliseconds;
        samples.add(ByteSample(nowMs, task.receivedBytes));
        // فقط نمونه‌های ۴ ثانیه اخیر برای سرعت لحظه‌ای نگه داشته می‌شوند
        while (samples.length > 2 && samples.first.timeMs < nowMs - 4000) {
          samples.removeAt(0);
        }
        if (nowMs - lastUiMs > 300) {
          lastUiMs = nowMs;
          // سرعت لحظه‌ای پنجره ۳ ثانیه‌ای، نه میانگین کل عمر دانلود
          final startMs = nowMs > 3000 ? nowMs - 3000 : samples.first.timeMs;
          final bytesDelta =
              cumulativeBytesAt(samples, nowMs) -
              cumulativeBytesAt(samples, startMs);
          final spanSec = (nowMs - startMs) / 1000.0;
          task.speedBps = spanSec > 0 ? bytesDelta / spanSec : 0;
          _notify();
        }
      }

      await sink.flush();
      await sink.close();
      sink = null;
      run.sink = null;
      task.speedBps = 0;

      if (run.cancelRequested) {
        await _deletePart(task);
        task.receivedBytes = 0;
        task.status = DownloadStatus.cancelled;
      } else if (run.pauseRequested) {
        // فایل .part می‌ماند تا ادامه دانلود ممکن باشد
        task.status = DownloadStatus.paused;
      } else if (task.totalBytes > 0 && task.receivedBytes != task.totalBytes) {
        // بررسی سلامت: حجم دریافتی با حجم اعلامی سرور نمی‌خواند
        task.status = DownloadStatus.failed;
        task.errorMessage =
            'دانلود ناقص ماند (${task.receivedBytes} از ${task.totalBytes} بایت)؛ '
            'با «ادامه» از همان‌جا ادامه پیدا می‌کند.';
      } else {
        await _finishComplete(task, partFile);
      }
    } catch (e) {
      // اول سینک بسته می‌شود، بعد درباره فایل تصمیم گرفته می‌شود
      try {
        await sink?.flush();
        await sink?.close();
      } catch (_) {}
      run.sink = null;
      task.speedBps = 0;
      if (run.cancelRequested) {
        await _deletePart(task);
        task.receivedBytes = 0;
        task.status = DownloadStatus.cancelled;
      } else if (run.pauseRequested) {
        task.status = DownloadStatus.paused;
      } else {
        task.status = DownloadStatus.failed;
        task.errorMessage = e.toString().replaceAll('Exception: ', '');
        // فایل .part حذف نمی‌شود تا ادامه دانلود ممکن باشد
      }
    } finally {
      run.client?.close(force: true);
      _active.remove(task.id);
      _notify();
      _pumpQueue();
    }
  }

  Future<void> _finishComplete(DownloadTask task, File partFile) async {
    final finalFile = File(task.savePath!);
    if (await finalFile.exists()) await finalFile.delete();
    if (await partFile.exists()) {
      await partFile.rename(finalFile.path);
    }
    task.receivedBytes = task.totalBytes > 0
        ? task.totalBytes
        : task.receivedBytes;
    task.status = DownloadStatus.completed;
    task.speedBps = 0;
  }

  Future<String> _uniquePath(Directory dir, String fileName) async {
    var candidate = File('${dir.path}/$fileName');
    if (!await candidate.exists() &&
        !await File('${candidate.path}.part').exists()) {
      return candidate.path;
    }
    final dot = fileName.lastIndexOf('.');
    final stem = dot > 0 ? fileName.substring(0, dot) : fileName;
    final ext = dot > 0 ? fileName.substring(dot) : '';
    var counter = 1;
    while (await candidate.exists() ||
        await File('${candidate.path}.part').exists()) {
      candidate = File('${dir.path}/$stem($counter)$ext');
      counter++;
    }
    return candidate.path;
  }

  // ------------------------------------------------------------ نام فایل

  static String deriveFileName(Uri uri, String custom) {
    if (custom.trim().isNotEmpty) return sanitizeFileName(custom.trim());
    if (uri.pathSegments.isNotEmpty) {
      final last = Uri.decodeComponent(uri.pathSegments.last).trim();
      if (last.isNotEmpty && last.contains('.')) {
        return sanitizeFileName(last);
      }
    }
    return 'file_${DateTime.now().millisecondsSinceEpoch}.bin';
  }

  /// استخراج نام فایل از هدر Content-Disposition با پشتیبانی filename* یونیکد.
  static String? fileNameFromContentDisposition(String? header) {
    if (header == null || header.isEmpty) return null;
    final star = RegExp(r"filename\*\s*=\s*(?:UTF-8|utf-8)''([^;]+)")
        .firstMatch(header);
    if (star != null) {
      try {
        return sanitizeFileName(Uri.decodeComponent(star.group(1)!.trim()));
      } catch (_) {
        // ادامه با filename معمولی
      }
    }
    final plain = RegExp(r'filename\s*=\s*"?([^";]+)"?').firstMatch(header);
    if (plain != null) {
      return sanitizeFileName(plain.group(1)!.trim());
    }
    return null;
  }

  /// پاک‌سازی نام فایل و جلوگیری از خروج از پوشه دانلود با ../
  static String sanitizeFileName(String name) {
    var cleaned = name
        .replaceAll('\\', '_')
        .replaceAll('/', '_')
        .replaceAll(RegExp(r'[:*?"<>|\x00-\x1F]'), '_')
        .trim();
    // نقطه‌های ابتدایی و .. حذف می‌شوند تا مسیر ساخته نشود
    cleaned = cleaned.replaceAll(RegExp(r'^\.+'), '').trim();
    if (cleaned.isEmpty || cleaned == '..') {
      return 'download_${DateTime.now().millisecondsSinceEpoch}.bin';
    }
    // محدودیت طول نام با حفظ پسوند
    if (cleaned.length > 120) {
      final dot = cleaned.lastIndexOf('.');
      final ext = dot > 0 ? cleaned.substring(dot) : '';
      cleaned = '${cleaned.substring(0, 120 - ext.length)}$ext';
    }
    return cleaned;
  }

  static int? _totalFromContentRange(String? header) {
    if (header == null) return null;
    final match = RegExp(r'/(\d+)\s*$').firstMatch(header);
    return match == null ? null : int.tryParse(match.group(1)!);
  }
}

void unawaited(Future<void> future) {}
