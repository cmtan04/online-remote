import 'dart:async';
import 'dart:io';

import 'package:online_remote/core/models/protocol_error.dart';
import 'package:online_remote/core/models/remote_device.dart';
import 'package:online_remote/protocols/base/remote_driver.dart';

/// Driver điều khiển Roku TV / Roku Streaming Stick qua External Control Protocol (ECP HTTP).
class RokuDriver implements RemoteDriver {
  RemoteDevice? _device;
  HttpClient? _client;

  @override
  ProtocolType get protocolType => ProtocolType.roku;

  @override
  RemoteCapabilities capabilitiesFor(RemoteDevice device) {
    return const RemoteCapabilities(
      hasPower: true,
      hasVolume: true,
      hasDpad: true,
      hasKeyboard: true,
      touchpadMode: TouchpadMode.gestureSwipe,
      hasInputSource: true,
      supportsWakeOnLan: false,
    );
  }

  @override
  Future<DeviceAvailability> probeStatus(
    RemoteDevice device, {
    Duration timeout = const Duration(milliseconds: 1500),
  }) async {
    final client = HttpClient()..connectionTimeout = timeout;
    try {
      final uri = Uri(
        scheme: 'http',
        host: device.ip,
        port: device.port,
        path: '/query/device-info',
      );
      final req = await client.getUrl(uri).timeout(timeout);
      final resp = await req.close().timeout(timeout);
      await resp.drain<void>();
      return resp.statusCode == HttpStatus.ok
          ? DeviceAvailability.controllable
          : DeviceAvailability.unreachable;
    } on SocketException {
      return DeviceAvailability.unreachable;
    } on TimeoutException {
      return DeviceAvailability.unreachable;
    } on HttpException {
      return DeviceAvailability.unreachable;
    } finally {
      client.close(force: true);
    }
  }

  @override
  Future<RemoteSession> connect(RemoteDevice device) async {
    await disconnect();
    _device = device;
    _client = HttpClient()..connectionTimeout = const Duration(seconds: 3);
    return RemoteSession(
      device: device,
      capabilities: capabilitiesFor(device),
    );
  }

  @override
  Future<String?> pair(RemoteDevice device, {String? pin}) async => null;

  @override
  Future<void> disconnect() async {
    _client?.close(force: true);
    _client = null;
    _device = null;
  }

  @override
  Future<void> sendCommand(RemoteCommand command) async {
    final key = _mapCommand(command);
    await _postKeypress(key);
  }

  @override
  Future<void> sendText(String text) async {
    for (final rune in text.runes) {
      final char = String.fromCharCode(rune);
      final encoded = char == ' ' ? '%20' : Uri.encodeQueryComponent(char);
      await _postKeypress('Lit_$encoded');
    }
  }

  @override
  Future<void> movePointer({required double dx, required double dy}) async {
    throw const ProtocolError(
      code: ProtocolErrorCode.unsupportedCommand,
      message: 'Roku sử dụng chế độ vuốt cử chỉ (gestureSwipe).',
    );
  }

  @override
  Future<void> clickPointer() async {
    await sendCommand(RemoteCommand.dpadOk);
  }

  Future<void> _postKeypress(String key) async {
    final device = _device;
    final client = _client;
    if (device == null || client == null) {
      throw const ProtocolError(
        code: ProtocolErrorCode.unreachable,
        message: 'Chưa kết nối tới thiết bị Roku.',
      );
    }
    try {
      final uri = Uri.parse('http://${device.ip}:${device.port}/keypress/$key');
      final req = await client.postUrl(uri).timeout(const Duration(seconds: 3));
      final resp = await req.close().timeout(const Duration(seconds: 3));
      await resp.drain<void>();
      if (resp.statusCode >= 400) {
        throw ProtocolError(
          code: ProtocolErrorCode.protocolFailure,
          message: 'Roku ECP trả mã lỗi HTTP ${resp.statusCode}.',
        );
      }
    } on TimeoutException {
      throw const ProtocolError(
        code: ProtocolErrorCode.timeout,
        message: 'Hết thời gian gửi lệnh tới Roku.',
      );
    } on SocketException catch (e) {
      throw ProtocolError(
        code: ProtocolErrorCode.unreachable,
        message: 'Không thể gửi lệnh tới Roku: ${e.message}',
      );
    }
  }

  String _mapCommand(RemoteCommand command) {
    switch (command) {
      case RemoteCommand.powerToggle:
      case RemoteCommand.powerOn:
      case RemoteCommand.powerOff:
        return 'Power';
      case RemoteCommand.volumeUp:
        return 'VolumeUp';
      case RemoteCommand.volumeDown:
        return 'VolumeDown';
      case RemoteCommand.mute:
        return 'VolumeMute';
      case RemoteCommand.dpadUp:
        return 'Up';
      case RemoteCommand.dpadDown:
        return 'Down';
      case RemoteCommand.dpadLeft:
        return 'Left';
      case RemoteCommand.dpadRight:
        return 'Right';
      case RemoteCommand.dpadOk:
        return 'Select';
      case RemoteCommand.back:
        return 'Back';
      case RemoteCommand.home:
        return 'Home';
      case RemoteCommand.sourceInput:
        return 'InputHDMI1';
    }
  }
}
