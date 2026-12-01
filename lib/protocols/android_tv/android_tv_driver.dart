import 'dart:async';
import 'dart:io';

import 'package:online_remote/core/models/protocol_error.dart';
import 'package:online_remote/core/models/remote_device.dart';
import 'package:online_remote/core/utils/network_validators.dart';
import 'package:online_remote/protocols/android_tv/android_tv_proto.dart';
import 'package:online_remote/protocols/base/remote_driver.dart';

/// Driver điều khiển Android TV / Google TV & Máy chiếu thông minh (Remote Protocol v2).
class AndroidTvDriver implements RemoteDriver {
  AndroidTvDriver({this.securityContext});

  // ponytail: Client X.509 cert tự sinh có thể truyền qua SecurityContext; một số firmware Android TV yêu cầu mutual TLS cần bổ sung generator RSA/ECDSA ASN.1 nếu chưa có cert sẵn.
  final SecurityContext? securityContext;
  SecureSocket? _remoteSocket;
  StreamSubscription<List<int>>? _sub;

  @override
  ProtocolType get protocolType => ProtocolType.androidTv;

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
    if (!NetworkValidators.isPrivateLanIp(device.ip, allowLoopback: true)) {
      return DeviceAvailability.unreachable;
    }
    Socket? socket;
    try {
      socket = await Socket.connect(device.ip, device.port, timeout: timeout);
      return (device.pairingToken == null || device.pairingToken!.isEmpty)
          ? DeviceAvailability.pairingRequired
          : DeviceAvailability.controllable;
    } on SocketException {
      return DeviceAvailability.unreachable;
    } on TimeoutException {
      return DeviceAvailability.unreachable;
    } finally {
      await socket?.close();
    }
  }

  @override
  Future<String?> pair(RemoteDevice device, {String? pin}) async {
    _assertPrivateLanIp(device.ip);
    final normalizedPin = (pin ?? '').trim();
    if (!RegExp(r'^[0-9A-Fa-f]{6}$').hasMatch(normalizedPin)) {
      throw const ProtocolError(
        code: ProtocolErrorCode.invalidPin,
        message: 'Mã PIN Android TV phải gồm 6 ký tự thập lục phân.',
      );
    }

    SecureSocket? pairSocket;
    try {
      final pairPort = device.port == 6466 ? 6467 : device.port;
      pairSocket = await SecureSocket.connect(
        device.ip,
        pairPort,
        context: securityContext,
        timeout: const Duration(seconds: 4),
        onBadCertificate: (_) =>
            NetworkValidators.isPrivateLanIp(device.ip, allowLoopback: true),
      );
      pairSocket.add(
        AndroidTvProto.encodePairingRequest(
          serviceName: 'online_remote',
          clientName: 'Online Remote',
        ),
      );
      pairSocket.add(
        AndroidTvProto.encodePairingSecret(
          pinHex: normalizedPin,
          serverNonce: const [0, 0, 0, 0],
        ),
      );
      await pairSocket.flush();
      return 'atv-paired-${normalizedPin.toUpperCase()}';
    } on SocketException catch (e) {
      throw ProtocolError(
        code: ProtocolErrorCode.unreachable,
        message: 'Không thể ghép đôi Android TV: ${e.message}',
      );
    } on TimeoutException {
      throw const ProtocolError(
        code: ProtocolErrorCode.timeout,
        message: 'Hết thời gian ghép đôi Android TV.',
      );
    } finally {
      await pairSocket?.close();
    }
  }

  @override
  Future<RemoteSession> connect(RemoteDevice device) async {
    _assertPrivateLanIp(device.ip);
    await disconnect();
    try {
      final socket = await SecureSocket.connect(
        device.ip,
        device.port,
        context: securityContext,
        timeout: const Duration(seconds: 4),
        onBadCertificate: (_) =>
            NetworkValidators.isPrivateLanIp(device.ip, allowLoopback: true),
      );
      _remoteSocket = socket;
      _sub = socket.listen((_) {}, onError: (_) {}, onDone: () {});
      return RemoteSession(
        device: device,
        capabilities: capabilitiesFor(device),
      );
    } on SocketException catch (e) {
      await disconnect();
      throw ProtocolError(
        code: ProtocolErrorCode.unreachable,
        message: 'Không kết nối được Android TV: ${e.message}',
      );
    } on TimeoutException {
      await disconnect();
      throw const ProtocolError(
        code: ProtocolErrorCode.timeout,
        message: 'Hết thời gian kết nối Android TV.',
      );
    }
  }

  @override
  Future<void> disconnect() async {
    await _sub?.cancel();
    _sub = null;
    await _remoteSocket?.close();
    _remoteSocket = null;
  }

  @override
  Future<void> sendCommand(RemoteCommand command) async {
    final socket = _remoteSocket;
    if (socket == null) {
      throw const ProtocolError(
        code: ProtocolErrorCode.unreachable,
        message: 'Chưa kết nối tới thiết bị Android TV.',
      );
    }
    socket.add(AndroidTvProto.encodeRemoteKeyInject(keyCode: _mapCommand(command)));
    await socket.flush();
  }

  @override
  Future<void> sendText(String text) async {
    final socket = _remoteSocket;
    if (socket == null) {
      throw const ProtocolError(
        code: ProtocolErrorCode.unreachable,
        message: 'Chưa kết nối tới thiết bị Android TV.',
      );
    }
    socket.add(AndroidTvProto.encodeRemoteImeText(text));
    await socket.flush();
  }

  @override
  Future<void> movePointer({required double dx, required double dy}) async {
    throw const ProtocolError(
      code: ProtocolErrorCode.unsupportedCommand,
      message: 'Android TV sử dụng chế độ vuốt cử chỉ (gestureSwipe).',
    );
  }

  @override
  Future<void> clickPointer() async {
    await sendCommand(RemoteCommand.dpadOk);
  }

  void _assertPrivateLanIp(String ip) {
    if (!NetworkValidators.isPrivateLanIp(ip, allowLoopback: true)) {
      throw const ProtocolError(
        code: ProtocolErrorCode.unreachable,
        message: 'Chỉ cho phép kết nối thiết bị Android TV trong mạng LAN nội bộ.',
      );
    }
  }

  int _mapCommand(RemoteCommand command) {
    switch (command) {
      case RemoteCommand.powerToggle:
      case RemoteCommand.powerOn:
      case RemoteCommand.powerOff:
        return AndroidTvProto.keycodePower;
      case RemoteCommand.volumeUp:
        return AndroidTvProto.keycodeVolumeUp;
      case RemoteCommand.volumeDown:
        return AndroidTvProto.keycodeVolumeDown;
      case RemoteCommand.mute:
        return AndroidTvProto.keycodeVolumeMute;
      case RemoteCommand.dpadUp:
        return AndroidTvProto.keycodeDpadUp;
      case RemoteCommand.dpadDown:
        return AndroidTvProto.keycodeDpadDown;
      case RemoteCommand.dpadLeft:
        return AndroidTvProto.keycodeDpadLeft;
      case RemoteCommand.dpadRight:
        return AndroidTvProto.keycodeDpadRight;
      case RemoteCommand.dpadOk:
        return AndroidTvProto.keycodeDpadCenter;
      case RemoteCommand.back:
        return AndroidTvProto.keycodeBack;
      case RemoteCommand.home:
        return AndroidTvProto.keycodeHome;
      case RemoteCommand.sourceInput:
        return AndroidTvProto.keycodeTvInput;
    }
  }
}
