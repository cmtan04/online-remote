/// Cấu hình người dùng lưu cục bộ trên thiết bị.
class AppSettings {
  const AppSettings({
    this.hapticEnabled = true,
    this.demoModeEnabled = true,
    this.lastDeviceId,
  });

  final bool hapticEnabled;
  final bool demoModeEnabled;
  final String? lastDeviceId;

  AppSettings copyWith({
    bool? hapticEnabled,
    bool? demoModeEnabled,
    String? lastDeviceId,
    bool clearLastDeviceId = false,
  }) {
    return AppSettings(
      hapticEnabled: hapticEnabled ?? this.hapticEnabled,
      demoModeEnabled: demoModeEnabled ?? this.demoModeEnabled,
      lastDeviceId:
          clearLastDeviceId ? null : (lastDeviceId ?? this.lastDeviceId),
    );
  }

  Map<String, dynamic> toJson() => {
        'hapticEnabled': hapticEnabled,
        'demoModeEnabled': demoModeEnabled,
        'lastDeviceId': lastDeviceId,
      };

  factory AppSettings.fromJson(Map<String, dynamic> json) {
    return AppSettings(
      hapticEnabled: json['hapticEnabled'] as bool? ?? true,
      demoModeEnabled: json['demoModeEnabled'] as bool? ?? true,
      lastDeviceId: json['lastDeviceId'] as String?,
    );
  }
}
