/// Nhật ký lệnh nhận được trên thiết bị Demo để kiểm chứng trực quan trên UI.
class DemoCommandLog {
  const DemoCommandLog({
    required this.timestamp,
    required this.deviceId,
    required this.action,
    this.detail,
  });

  final DateTime timestamp;
  final String deviceId;
  final String action;
  final String? detail;
}
