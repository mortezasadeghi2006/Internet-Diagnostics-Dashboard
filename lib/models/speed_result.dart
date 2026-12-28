/// نتیجه کامل یک تست سرعت؛ برای تاریخچه و کپی خلاصه ذخیره می‌شود.
class SpeedResult {
  final DateTime at;
  final String serverLabel;
  final double? pingMs;
  final double? jitterMs;
  final double? downloadMbps;
  final double? uploadMbps;
  final double lossPercent;
  final double? loadedPingMs;

  const SpeedResult({
    required this.at,
    required this.serverLabel,
    this.pingMs,
    this.jitterMs,
    this.downloadMbps,
    this.uploadMbps,
    this.lossPercent = 0,
    this.loadedPingMs,
  });

  Map<String, dynamic> toJson() => {
    'at': at.toIso8601String(),
    'server': serverLabel,
    'ping': pingMs,
    'jitter': jitterMs,
    'download': downloadMbps,
    'upload': uploadMbps,
    'loss': lossPercent,
    'loadedPing': loadedPingMs,
  };

  factory SpeedResult.fromJson(Map<String, dynamic> json) => SpeedResult(
    at: DateTime.tryParse(json['at']?.toString() ?? '') ?? DateTime.now(),
    serverLabel: json['server']?.toString() ?? '-',
    pingMs: (json['ping'] as num?)?.toDouble(),
    jitterMs: (json['jitter'] as num?)?.toDouble(),
    downloadMbps: (json['download'] as num?)?.toDouble(),
    uploadMbps: (json['upload'] as num?)?.toDouble(),
    lossPercent: (json['loss'] as num?)?.toDouble() ?? 0,
    loadedPingMs: (json['loadedPing'] as num?)?.toDouble(),
  );

  String summaryText() {
    String v(double? x, [int digits = 1]) =>
        x == null ? '-' : x.toStringAsFixed(digits);
    return 'تست سرعت IDD — $serverLabel\n'
        'پینگ: ${v(pingMs, 0)} ms | جیتر: ${v(jitterMs)} ms | '
        'افت بسته: ${lossPercent.toStringAsFixed(0)}%\n'
        'دانلود: ${v(downloadMbps)} Mbps | آپلود: ${v(uploadMbps)} Mbps'
        '${loadedPingMs != null ? '\nپینگ زیر بار: ${v(loadedPingMs, 0)} ms' : ''}';
  }
}
