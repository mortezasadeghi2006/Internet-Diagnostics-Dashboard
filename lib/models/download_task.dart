enum DownloadStatus {
  scheduled,
  queued,
  downloading,
  paused,
  completed,
  cancelled,
  failed,
}

enum ScheduleMode { now, delay, clockTime }

/// یک وظیفه دانلود. وضعیت‌های لحظه‌ای (کلاینت و سینک) در سرویس نگه داشته
/// می‌شوند، نه در مدل، تا مدل قابل ذخیره‌سازی در JSON باشد.
class DownloadTask {
  final String id;
  final String url;
  final String customName;
  String fileName;
  DateTime startAt;
  DownloadStatus status;
  int receivedBytes;
  int totalBytes;
  double speedBps;
  String? savePath;
  String? errorMessage;

  DownloadTask({
    required this.id,
    required this.url,
    required this.customName,
    required this.fileName,
    required this.startAt,
    this.status = DownloadStatus.scheduled,
    this.receivedBytes = 0,
    this.totalBytes = -1,
    this.speedBps = 0,
    this.savePath,
    this.errorMessage,
  });

  double? get progress =>
      totalBytes > 0 ? (receivedBytes / totalBytes).clamp(0.0, 1.0) : null;

  /// زمان تخمینی باقی‌مانده بر اساس سرعت لحظه‌ای پنجره لغزان.
  Duration? get eta {
    if (totalBytes <= 0 || speedBps <= 0) return null;
    final remaining = totalBytes - receivedBytes;
    if (remaining <= 0) return Duration.zero;
    return Duration(seconds: (remaining / speedBps).ceil());
  }

  bool get isActive =>
      status == DownloadStatus.downloading || status == DownloadStatus.queued;

  Map<String, dynamic> toJson() => {
    'id': id,
    'url': url,
    'customName': customName,
    'fileName': fileName,
    'startAt': startAt.toIso8601String(),
    // دانلود در حال انجام بعد از ری‌استارت اپ به‌صورت متوقف‌شده برمی‌گردد
    // تا کاربر خودش ادامه‌اش دهد (فایل .part سر جایش است).
    'status': switch (status) {
      DownloadStatus.downloading ||
      DownloadStatus.queued => DownloadStatus.paused.name,
      _ => status.name,
    },
    'receivedBytes': receivedBytes,
    'totalBytes': totalBytes,
    'savePath': savePath,
    'errorMessage': errorMessage,
  };

  factory DownloadTask.fromJson(Map<String, dynamic> json) {
    final statusName = json['status']?.toString() ?? 'scheduled';
    final status = DownloadStatus.values.firstWhere(
      (s) => s.name == statusName,
      orElse: () => DownloadStatus.scheduled,
    );
    return DownloadTask(
      id:
          json['id']?.toString() ??
          DateTime.now().microsecondsSinceEpoch.toString(),
      url: json['url']?.toString() ?? '',
      customName: json['customName']?.toString() ?? '',
      fileName: json['fileName']?.toString() ?? 'download.bin',
      startAt:
          DateTime.tryParse(json['startAt']?.toString() ?? '') ??
          DateTime.now(),
      status: status,
      receivedBytes: (json['receivedBytes'] as num?)?.toInt() ?? 0,
      totalBytes: (json['totalBytes'] as num?)?.toInt() ?? -1,
      savePath: json['savePath']?.toString(),
      errorMessage: json['errorMessage']?.toString(),
    );
  }
}
