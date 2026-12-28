/// یک نقطه از نمودار زنده سرعت.
class SpeedPoint {
  final double timeSec;
  final double mbps;
  final bool isUpload;

  const SpeedPoint(this.timeSec, this.mbps, this.isUpload);

  @override
  bool operator ==(Object other) =>
      other is SpeedPoint &&
      other.timeSec == timeSec &&
      other.mbps == mbps &&
      other.isUpload == isUpload;

  @override
  int get hashCode => Object.hash(timeSec, mbps, isUpload);
}
