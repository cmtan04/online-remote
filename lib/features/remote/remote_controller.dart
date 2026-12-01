import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:online_remote/core/haptics/haptic_service.dart';
import 'package:online_remote/core/models/demo_command_log.dart';
import 'package:online_remote/core/models/protocol_error.dart';
import 'package:online_remote/core/models/remote_device.dart';
import 'package:online_remote/core/storage/app_storage.dart';
import 'package:online_remote/protocols/base/remote_driver.dart';
import 'package:online_remote/protocols/demo/demo_driver.dart';
import 'package:online_remote/protocols/discovery/wake_on_lan.dart';
import 'package:online_remote/protocols/registry/protocol_registry.dart';

/// Điều phối phiên điều khiển thống nhất trên RemoteScreen.
class RemoteController extends ChangeNotifier {
  RemoteController({
    required this.deviceId,
    required this._storage,
    required this._registry,
    required this._haptics,
    required this._wol,
    this._demoDriver,
  });

  final String deviceId;
  final AppStorage _storage;
  final ProtocolRegistry _registry;
  final HapticService _haptics;
  final WakeOnLanService _wol;
  final DemoDriver? _demoDriver;

  RemoteDevice? _device;
  RemoteDriver? _driver;
  RemoteCapabilities _capabilities = const RemoteCapabilities();
  bool _isConnecting = true;
  bool _disconnected = false;
  String? _errorMessage;

  Timer? _pointerTimer;
  double _pendingDx = 0;
  double _pendingDy = 0;

  RemoteDevice? get device => _device;
  RemoteCapabilities get capabilities => _capabilities;
  bool get isConnecting => _isConnecting;
  String? get errorMessage => _errorMessage;
  bool get canOfferWol =>
      _capabilities.supportsWakeOnLan && _device?.macAddress != null;
  ValueListenable<List<DemoCommandLog>>? get demoLogs =>
      (_device?.isDemo ?? false) ? _demoDriver?.commandLogs : null;

  Future<void> initialize() async {
    _isConnecting = true;
    _errorMessage = null;
    notifyListeners();

    final saved = _storage.loadDevices();
    final settings = _storage.loadSettings();
    final all = <RemoteDevice>[
      ...saved,
      if (settings.demoModeEnabled) ...DemoDriver.seedDevices(),
    ];

    RemoteDevice? found;
    for (final d in all) {
      if (d.id == deviceId) {
        found = d;
        break;
      }
    }

    if (found == null) {
      _isConnecting = false;
      _errorMessage = 'Không tìm thấy thiết bị đã lưu.';
      notifyListeners();
      return;
    }

    _device = found;
    _driver = _registry.driverFor(found.protocol);
    _capabilities = _driver!.capabilitiesFor(found);

    try {
      final session = await _driver!.connect(found);
      _capabilities = session.capabilities;
      _disconnected = false;
      await _storage.saveSettings(settings.copyWith(lastDeviceId: found.id));
    } on ProtocolError catch (e) {
      _errorMessage = e.message;
    } catch (e) {
      _errorMessage = 'Không thể kết nối: $e';
    } finally {
      _isConnecting = false;
      notifyListeners();
    }
  }

  Future<void> sendCommand(RemoteCommand command) async {
    final driver = _driver;
    if (driver == null) return;
    await _haptics.lightTap();
    try {
      await driver.sendCommand(command);
      if (_errorMessage != null) {
        _errorMessage = null;
        notifyListeners();
      }
    } on ProtocolError catch (e) {
      _errorMessage = e.message;
      notifyListeners();
    }
  }

  Future<void> sendText(String text) async {
    final driver = _driver;
    if (driver == null || text.isEmpty) return;
    await _haptics.lightTap();
    try {
      await driver.sendText(text);
    } on ProtocolError catch (e) {
      _errorMessage = e.message;
      notifyListeners();
    }
  }

  Future<void> wakeDevice() async {
    final mac = _device?.macAddress;
    if (mac == null) return;
    await _haptics.lightTap();
    try {
      await _wol.sendMagicPacket(mac);
    } on ProtocolError catch (e) {
      _errorMessage = e.message;
      notifyListeners();
    }
  }

  /// Gom delta rê chuột trong cửa sổ 16ms (~60Hz) để không làm ngập socket.
  void onPointerMove(double dx, double dy) {
    _pendingDx += dx;
    _pendingDy += dy;
    _pointerTimer ??= Timer(
      const Duration(milliseconds: 16),
      () => unawaited(_flushPointer()),
    );
  }

  Future<void> _flushPointer() async {
    _pointerTimer = null;
    final dx = _pendingDx;
    final dy = _pendingDy;
    _pendingDx = 0;
    _pendingDy = 0;
    if (dx == 0 && dy == 0) return;
    final driver = _driver;
    if (driver == null) return;
    try {
      await driver.movePointer(dx: dx, dy: dy);
    } on ProtocolError catch (e) {
      _errorMessage = e.message;
      notifyListeners();
    }
  }

  Future<void> onPointerTap() async {
    final driver = _driver;
    if (driver == null) return;
    await _haptics.selectionClick();
    try {
      await driver.clickPointer();
    } on ProtocolError catch (e) {
      _errorMessage = e.message;
      notifyListeners();
    }
  }

  Future<void> onGestureSwipe(Offset delta) async {
    if (delta.distance < 12) return;
    final RemoteCommand command;
    if (delta.dx.abs() >= delta.dy.abs()) {
      command =
          delta.dx > 0 ? RemoteCommand.dpadRight : RemoteCommand.dpadLeft;
    } else {
      command = delta.dy > 0 ? RemoteCommand.dpadDown : RemoteCommand.dpadUp;
    }
    await sendCommand(command);
  }

  Future<void> disconnect() async {
    if (_disconnected) return;
    _disconnected = true;
    _pointerTimer?.cancel();
    _pointerTimer = null;
    final driver = _driver;
    if (driver != null) {
      await driver.disconnect();
    }
  }

  @override
  void dispose() {
    unawaited(disconnect());
    super.dispose();
  }
}
