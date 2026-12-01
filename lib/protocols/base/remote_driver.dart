import 'package:online_remote/core/models/remote_device.dart';

/// Phiên làm việc đang mở tới một thiết bị điều khiển qua LAN.
class RemoteSession {
  const RemoteSession({
    required this.device,
    required this.capabilities,
  });

  final RemoteDevice device;
  final RemoteCapabilities capabilities;
}

/// Hợp đồng thống nhất cho toàn bộ driver điều khiển TV / Máy chiếu.
abstract interface class RemoteDriver {
  ProtocolType get protocolType;

  RemoteCapabilities capabilitiesFor(RemoteDevice device);

  Future<DeviceAvailability> probeStatus(
    RemoteDevice device, {
    Duration timeout = const Duration(milliseconds: 1500),
  });

  Future<RemoteSession> connect(RemoteDevice device);

  Future<String?> pair(RemoteDevice device, {String? pin});

  Future<void> disconnect();

  Future<void> sendCommand(RemoteCommand command);

  Future<void> sendText(String text);

  Future<void> movePointer({required double dx, required double dy});

  Future<void> clickPointer();
}
