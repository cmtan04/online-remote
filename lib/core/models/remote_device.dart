/// Loại thiết bị hỗ trợ trong Online Remote.
enum DeviceType {
  tv,
  projector,
}

/// Các giao thức điều khiển qua mạng Wi-Fi/LAN.
enum ProtocolType {
  lgWebOs,
  samsungTizen,
  androidTv,
  roku,
  pjlink,
  demo,
}

/// Trạng thái khả dụng theo thời gian thực của thiết bị trên màn hình Kết nối.
enum DeviceAvailability {
  checking,
  controllable,
  pairingRequired,
  unreachable,
}

/// Tập lệnh điều khiển thống nhất cho TV & Máy chiếu.
enum RemoteCommand {
  powerToggle,
  powerOn,
  powerOff,
  volumeUp,
  volumeDown,
  mute,
  dpadUp,
  dpadDown,
  dpadLeft,
  dpadRight,
  dpadOk,
  back,
  home,
  sourceInput,
}

/// Chế độ Touchpad phụ thuộc giao thức (không phân biệt TV hay máy chiếu).
enum TouchpadMode {
  none,
  gestureSwipe,
  nativePointer,
}

/// Tập năng lực do từng giao thức/thiết bị công bố để điều khiển UI thống nhất.
class RemoteCapabilities {
  const RemoteCapabilities({
    this.hasPower = true,
    this.hasVolume = true,
    this.hasDpad = true,
    this.hasKeyboard = false,
    this.touchpadMode = TouchpadMode.none,
    this.hasInputSource = true,
    this.supportsWakeOnLan = false,
  });

  final bool hasPower;
  final bool hasVolume;
  final bool hasDpad;
  final bool hasKeyboard;
  final TouchpadMode touchpadMode;
  final bool hasInputSource;
  final bool supportsWakeOnLan;

  bool get hasTouchpad => touchpadMode != TouchpadMode.none;

  RemoteCapabilities copyWith({
    bool? hasPower,
    bool? hasVolume,
    bool? hasDpad,
    bool? hasKeyboard,
    TouchpadMode? touchpadMode,
    bool? hasInputSource,
    bool? supportsWakeOnLan,
  }) {
    return RemoteCapabilities(
      hasPower: hasPower ?? this.hasPower,
      hasVolume: hasVolume ?? this.hasVolume,
      hasDpad: hasDpad ?? this.hasDpad,
      hasKeyboard: hasKeyboard ?? this.hasKeyboard,
      touchpadMode: touchpadMode ?? this.touchpadMode,
      hasInputSource: hasInputSource ?? this.hasInputSource,
      supportsWakeOnLan: supportsWakeOnLan ?? this.supportsWakeOnLan,
    );
  }

  Map<String, dynamic> toJson() => {
        'hasPower': hasPower,
        'hasVolume': hasVolume,
        'hasDpad': hasDpad,
        'hasKeyboard': hasKeyboard,
        'touchpadMode': touchpadMode.name,
        'hasInputSource': hasInputSource,
        'supportsWakeOnLan': supportsWakeOnLan,
      };

  factory RemoteCapabilities.fromJson(Map<String, dynamic> json) {
    final modeName = json['touchpadMode'] as String?;
    final mode = TouchpadMode.values.firstWhere(
      (value) => value.name == modeName,
      orElse: () => TouchpadMode.none,
    );
    return RemoteCapabilities(
      hasPower: json['hasPower'] as bool? ?? true,
      hasVolume: json['hasVolume'] as bool? ?? true,
      hasDpad: json['hasDpad'] as bool? ?? true,
      hasKeyboard: json['hasKeyboard'] as bool? ?? false,
      touchpadMode: mode,
      hasInputSource: json['hasInputSource'] as bool? ?? true,
      supportsWakeOnLan: json['supportsWakeOnLan'] as bool? ?? false,
    );
  }
}

/// Thông tin một thiết bị TV hoặc máy chiếu đã lưu / phát hiện trong LAN.
class RemoteDevice {
  const RemoteDevice({
    required this.id,
    required this.name,
    required this.ip,
    required this.port,
    required this.deviceType,
    required this.protocol,
    required this.capabilities,
    this.macAddress,
    this.pairingToken,
    this.lastUsedAt,
    this.isDemo = false,
  });

  final String id;
  final String name;
  final String ip;
  final int port;
  final DeviceType deviceType;
  final ProtocolType protocol;
  final RemoteCapabilities capabilities;
  final String? macAddress;
  final String? pairingToken;
  final DateTime? lastUsedAt;
  final bool isDemo;

  RemoteDevice copyWith({
    String? id,
    String? name,
    String? ip,
    int? port,
    DeviceType? deviceType,
    ProtocolType? protocol,
    RemoteCapabilities? capabilities,
    String? macAddress,
    String? pairingToken,
    DateTime? lastUsedAt,
    bool? isDemo,
  }) {
    return RemoteDevice(
      id: id ?? this.id,
      name: name ?? this.name,
      ip: ip ?? this.ip,
      port: port ?? this.port,
      deviceType: deviceType ?? this.deviceType,
      protocol: protocol ?? this.protocol,
      capabilities: capabilities ?? this.capabilities,
      macAddress: macAddress ?? this.macAddress,
      pairingToken: pairingToken ?? this.pairingToken,
      lastUsedAt: lastUsedAt ?? this.lastUsedAt,
      isDemo: isDemo ?? this.isDemo,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'ip': ip,
        'port': port,
        'deviceType': deviceType.name,
        'protocol': protocol.name,
        'capabilities': capabilities.toJson(),
        'macAddress': macAddress,
        'pairingToken': pairingToken,
        'lastUsedAt': lastUsedAt?.toIso8601String(),
        'isDemo': isDemo,
      };

  factory RemoteDevice.fromJson(Map<String, dynamic> json) {
    final typeName = json['deviceType'] as String?;
    final protoName = json['protocol'] as String?;
    final rawCaps = json['capabilities'];
    final lastUsedRaw = json['lastUsedAt'] as String?;

    return RemoteDevice(
      id: json['id'] as String,
      name: json['name'] as String,
      ip: json['ip'] as String,
      port: (json['port'] as num).toInt(),
      deviceType: DeviceType.values.firstWhere(
        (v) => v.name == typeName,
        orElse: () => DeviceType.tv,
      ),
      protocol: ProtocolType.values.firstWhere(
        (v) => v.name == protoName,
        orElse: () => ProtocolType.roku,
      ),
      capabilities: rawCaps is Map<String, dynamic>
          ? RemoteCapabilities.fromJson(rawCaps)
          : const RemoteCapabilities(),
      macAddress: json['macAddress'] as String?,
      pairingToken: json['pairingToken'] as String?,
      lastUsedAt: lastUsedRaw != null ? DateTime.tryParse(lastUsedRaw) : null,
      isDemo: json['isDemo'] as bool? ?? false,
    );
  }
}

/// Trạng thái hiển thị từng dòng trong màn hình Kết nối.
class DeviceWithStatus {
  const DeviceWithStatus({
    required this.device,
    required this.availability,
    this.lastCheckedAt,
    this.statusDetail,
  });

  final RemoteDevice device;
  final DeviceAvailability availability;
  final DateTime? lastCheckedAt;
  final String? statusDetail;

  DeviceWithStatus copyWith({
    RemoteDevice? device,
    DeviceAvailability? availability,
    DateTime? lastCheckedAt,
    String? statusDetail,
  }) {
    return DeviceWithStatus(
      device: device ?? this.device,
      availability: availability ?? this.availability,
      lastCheckedAt: lastCheckedAt ?? this.lastCheckedAt,
      statusDetail: statusDetail ?? this.statusDetail,
    );
  }
}
