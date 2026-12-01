import 'package:flutter/foundation.dart';
import 'package:online_remote/core/models/demo_command_log.dart';
import 'package:online_remote/core/models/protocol_error.dart';
import 'package:online_remote/core/models/remote_device.dart';
import 'package:online_remote/protocols/base/remote_driver.dart';

/// Driver giả lập cho phép trải nghiệm đủ luồng khi chưa có TV/máy chiếu thật.
class DemoDriver implements RemoteDriver {
  static const String demoTvId = 'demo-tv-01';
  static const String demoProjectorId = 'demo-proj-01';

  final ValueNotifier<bool> projectorOnline = ValueNotifier<bool>(false);
  final ValueNotifier<List<DemoCommandLog>> commandLogs =
      ValueNotifier<List<DemoCommandLog>>(const []);

  RemoteDevice? _connectedDevice;

  bool get isProjectorOnline => projectorOnline.value;

  void setProjectorOnline(bool online) {
    projectorOnline.value = online;
  }

  void clearLogs() {
    commandLogs.value = const [];
  }

  static List<RemoteDevice> seedDevices() {
    return const [
      RemoteDevice(
        id: demoTvId,
        name: 'Demo Smart TV — Phòng khách',
        ip: '192.168.1.101',
        port: 3000,
        deviceType: DeviceType.tv,
        protocol: ProtocolType.demo,
        macAddress: '00:11:22:33:44:55',
        capabilities: RemoteCapabilities(
          hasPower: true,
          hasVolume: true,
          hasDpad: true,
          hasKeyboard: true,
          touchpadMode: TouchpadMode.nativePointer,
          hasInputSource: true,
          supportsWakeOnLan: true,
        ),
        isDemo: true,
      ),
      RemoteDevice(
        id: demoProjectorId,
        name: 'Demo Projector — Phòng họp',
        ip: '192.168.1.102',
        port: 4352,
        deviceType: DeviceType.projector,
        protocol: ProtocolType.demo,
        macAddress: '00:11:22:33:44:66',
        capabilities: RemoteCapabilities(
          hasPower: true,
          hasVolume: true,
          hasDpad: true,
          hasKeyboard: true,
          touchpadMode: TouchpadMode.gestureSwipe,
          hasInputSource: true,
          supportsWakeOnLan: true,
        ),
        isDemo: true,
      ),
    ];
  }

  @override
  ProtocolType get protocolType => ProtocolType.demo;

  @override
  RemoteCapabilities capabilitiesFor(RemoteDevice device) {
    if (device.id == demoProjectorId) {
      return const RemoteCapabilities(
        hasPower: true,
        hasVolume: true,
        hasDpad: true,
        hasKeyboard: true,
        touchpadMode: TouchpadMode.gestureSwipe,
        hasInputSource: true,
        supportsWakeOnLan: true,
      );
    }
    return const RemoteCapabilities(
      hasPower: true,
      hasVolume: true,
      hasDpad: true,
      hasKeyboard: true,
      touchpadMode: TouchpadMode.nativePointer,
      hasInputSource: true,
      supportsWakeOnLan: true,
    );
  }

  @override
  Future<DeviceAvailability> probeStatus(
    RemoteDevice device, {
    Duration timeout = const Duration(milliseconds: 1500),
  }) async {
    if (device.id == demoProjectorId) {
      return projectorOnline.value
          ? DeviceAvailability.controllable
          : DeviceAvailability.unreachable;
    }
    return DeviceAvailability.controllable;
  }

  @override
  Future<RemoteSession> connect(RemoteDevice device) async {
    final availability = await probeStatus(device);
    if (availability != DeviceAvailability.controllable) {
      throw const ProtocolError(
        code: ProtocolErrorCode.unreachable,
        message: 'Thiết bị Demo đang ở trạng thái ngoại tuyến.',
      );
    }
    _connectedDevice = device;
    return RemoteSession(
      device: device,
      capabilities: capabilitiesFor(device),
    );
  }

  @override
  Future<String?> pair(RemoteDevice device, {String? pin}) async =>
      'demo-paired-token';

  @override
  Future<void> disconnect() async {
    _connectedDevice = null;
  }

  @override
  Future<void> sendCommand(RemoteCommand command) async {
    final device = _ensureConnected();
    _record(device.id, 'command', command.name);
  }

  @override
  Future<void> sendText(String text) async {
    final device = _ensureConnected();
    _record(device.id, 'text', text);
  }

  @override
  Future<void> movePointer({required double dx, required double dy}) async {
    final device = _ensureConnected();
    _record(
      device.id,
      'movePointer',
      'dx=${dx.round()}, dy=${dy.round()}',
    );
  }

  @override
  Future<void> clickPointer() async {
    final device = _ensureConnected();
    _record(device.id, 'clickPointer', 'tap');
  }

  RemoteDevice _ensureConnected() {
    final current = _connectedDevice;
    if (current == null) {
      throw const ProtocolError(
        code: ProtocolErrorCode.unreachable,
        message: 'Chưa kết nối phiên Demo.',
      );
    }
    if (current.id == demoProjectorId && !projectorOnline.value) {
      throw const ProtocolError(
        code: ProtocolErrorCode.unreachable,
        message: 'Demo Projector đã chuyển sang ngoại tuyến.',
      );
    }
    return current;
  }

  void _record(String deviceId, String action, String? detail) {
    final entry = DemoCommandLog(
      timestamp: DateTime.now(),
      deviceId: deviceId,
      action: action,
      detail: detail,
    );
    final next = [entry, ...commandLogs.value];
    commandLogs.value = next.length > 30 ? next.sublist(0, 30) : next;
  }
}
