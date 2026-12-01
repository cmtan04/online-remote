import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:online_remote/core/models/protocol_error.dart';
import 'package:online_remote/core/models/remote_device.dart';
import 'package:online_remote/core/utils/network_validators.dart';
import 'package:online_remote/protocols/base/remote_driver.dart';

/// Driver điều khiển Smart TV Samsung Tizen 2016+ & Máy chiếu The Freestyle.
class SamsungTizenDriver implements RemoteDriver {
  SamsungTizenDriver({this.useSecureSocketForPrivateLan = true});

  final bool useSecureSocketForPrivateLan;
  WebSocket? _socket;
  StreamSubscription<dynamic>? _sub;

  @override
  ProtocolType get protocolType => ProtocolType.samsungTizen;

  @override
  RemoteCapabilities capabilitiesFor(RemoteDevice device) {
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

  @override
  Future<DeviceAvailability> probeStatus(
    RemoteDevice device, {
    Duration timeout = const Duration(milliseconds: 1500),
  }) async {
    if (!NetworkValidators.isPrivateLanIp(device.ip, allowLoopback: true)) {
      return DeviceAvailability.unreachable;
    }
    final probePort =
        useSecureSocketForPrivateLan && device.port == 8002 ? 8001 : device.port;
    final client = HttpClient()..connectionTimeout = timeout;
    try {
      final uri = Uri(
        scheme: 'http',
        host: device.ip,
        port: probePort,
        path: '/api/v2/',
      );
      final req = await client.getUrl(uri).timeout(timeout);
      final resp = await req.close().timeout(timeout);
      await resp.drain<void>();
      if (resp.statusCode != HttpStatus.ok) {
        return DeviceAvailability.unreachable;
      }
      return (device.pairingToken == null || device.pairingToken!.isEmpty)
          ? DeviceAvailability.pairingRequired
          : DeviceAvailability.controllable;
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
  Future<String?> pair(RemoteDevice device, {String? pin}) async {
    _assertPrivateLanIp(device.ip);
    WebSocket? ws;
    try {
      ws = await _openChannel(device);
      final completer = Completer<String?>();
      final sub = ws.listen(
        (raw) {
          final msg = jsonDecode(raw.toString()) as Map<String, dynamic>;
          if (msg['event'] == 'ms.channel.connect') {
            final data = msg['data'] as Map<String, dynamic>?;
            if (!completer.isCompleted) {
              completer.complete(data?['token'] as String?);
            }
          } else if (msg['event'] == 'ms.channel.unauthorized') {
            if (!completer.isCompleted) {
              completer.completeError(
                const ProtocolError(
                  code: ProtocolErrorCode.pairingRejected,
                  message: 'TV Samsung từ chối cấp quyền điều khiển.',
                ),
              );
            }
          }
        },
        onError: (Object err) {
          if (!completer.isCompleted) completer.completeError(err);
        },
      );
      final token = await completer.future.timeout(const Duration(seconds: 15));
      await sub.cancel();
      return token;
    } on TimeoutException {
      throw const ProtocolError(
        code: ProtocolErrorCode.timeout,
        message: 'Hết thời gian chờ nhấn Allow trên TV Samsung.',
      );
    } on ProtocolError {
      rethrow;
    } on SocketException catch (e) {
      throw ProtocolError(
        code: ProtocolErrorCode.unreachable,
        message: 'Không kết nối được Samsung Tizen: ${e.message}',
      );
    } finally {
      await ws?.close();
    }
  }

  @override
  Future<RemoteSession> connect(RemoteDevice device) async {
    _assertPrivateLanIp(device.ip);
    await disconnect();
    try {
      final ws = await _openChannel(device);
      _socket = ws;
      _sub = ws.listen((_) {}, onError: (_) {}, onDone: () {});
      return RemoteSession(
        device: device,
        capabilities: capabilitiesFor(device),
      );
    } on SocketException catch (e) {
      await disconnect();
      throw ProtocolError(
        code: ProtocolErrorCode.unreachable,
        message: 'Không kết nối được Samsung Tizen: ${e.message}',
      );
    }
  }

  @override
  Future<void> disconnect() async {
    await _sub?.cancel();
    _sub = null;
    await _socket?.close();
    _socket = null;
  }

  @override
  Future<void> sendCommand(RemoteCommand command) async {
    final socket = _socket;
    if (socket == null) {
      throw const ProtocolError(
        code: ProtocolErrorCode.unreachable,
        message: 'Chưa kết nối tới thiết bị Samsung.',
      );
    }
    final key = _mapCommand(command);
    socket.add(jsonEncode({
      'method': 'ms.remote.control',
      'params': {
        'Cmd': 'Click',
        'DataOfCmd': key,
        'Option': 'false',
        'TypeOfRemote': 'SendRemoteKey',
      },
    }));
  }

  @override
  Future<void> sendText(String text) async {
    final socket = _socket;
    if (socket == null) {
      throw const ProtocolError(
        code: ProtocolErrorCode.unreachable,
        message: 'Chưa kết nối tới thiết bị Samsung.',
      );
    }
    socket.add(jsonEncode({
      'method': 'ms.remote.control',
      'params': {
        'Cmd': base64Encode(utf8.encode(text)),
        'DataOfCmd': 'base64',
        'TypeOfRemote': 'SendInputString',
      },
    }));
  }

  @override
  Future<void> movePointer({required double dx, required double dy}) async {
    throw const ProtocolError(
      code: ProtocolErrorCode.unsupportedCommand,
      message: 'Samsung Tizen sử dụng chế độ vuốt cử chỉ (gestureSwipe).',
    );
  }

  @override
  Future<void> clickPointer() async {
    await sendCommand(RemoteCommand.dpadOk);
  }

  Future<WebSocket> _openChannel(RemoteDevice device) {
    final appName = base64Encode(utf8.encode('OnlineRemote'));
    final scheme = useSecureSocketForPrivateLan && device.port == 8002
        ? 'wss'
        : 'ws';
    final tokenPart =
        (device.pairingToken != null && device.pairingToken!.isNotEmpty)
            ? '&token=${Uri.encodeQueryComponent(device.pairingToken!)}'
            : '';
    final url =
        '$scheme://${device.ip}:${device.port}/api/v2/channels/samsung.remote.control?name=$appName$tokenPart';

    final client = HttpClient()
      ..connectionTimeout = const Duration(seconds: 3)
      ..badCertificateCallback = (cert, host, port) =>
          NetworkValidators.isPrivateLanIp(host, allowLoopback: true);
    return WebSocket.connect(url, customClient: client);
  }

  void _assertPrivateLanIp(String ip) {
    if (!NetworkValidators.isPrivateLanIp(ip, allowLoopback: true)) {
      throw const ProtocolError(
        code: ProtocolErrorCode.unreachable,
        message: 'Chỉ cho phép kết nối thiết bị Samsung trong mạng LAN nội bộ.',
      );
    }
  }

  String _mapCommand(RemoteCommand command) {
    switch (command) {
      case RemoteCommand.powerToggle:
      case RemoteCommand.powerOn:
      case RemoteCommand.powerOff:
        return 'KEY_POWER';
      case RemoteCommand.volumeUp:
        return 'KEY_VOLUP';
      case RemoteCommand.volumeDown:
        return 'KEY_VOLDOWN';
      case RemoteCommand.mute:
        return 'KEY_MUTE';
      case RemoteCommand.dpadUp:
        return 'KEY_UP';
      case RemoteCommand.dpadDown:
        return 'KEY_DOWN';
      case RemoteCommand.dpadLeft:
        return 'KEY_LEFT';
      case RemoteCommand.dpadRight:
        return 'KEY_RIGHT';
      case RemoteCommand.dpadOk:
        return 'KEY_ENTER';
      case RemoteCommand.back:
        return 'KEY_RETURN';
      case RemoteCommand.home:
        return 'KEY_HOME';
      case RemoteCommand.sourceInput:
        return 'KEY_SOURCE';
    }
  }
}
