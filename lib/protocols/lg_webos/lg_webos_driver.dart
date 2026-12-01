import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:online_remote/core/models/protocol_error.dart';
import 'package:online_remote/core/models/remote_device.dart';
import 'package:online_remote/core/utils/network_validators.dart';
import 'package:online_remote/protocols/base/remote_driver.dart';

/// Driver điều khiển Smart TV & Máy chiếu LG webOS (SSAP WebSocket + Pointer Socket).
class LgWebOsDriver implements RemoteDriver {
  WebSocket? _ssapSocket;
  WebSocket? _pointerSocket;
  StreamSubscription<dynamic>? _ssapSub;
  int _msgCounter = 0;
  final Map<String, Completer<Map<String, dynamic>>> _pendingRequests = {};

  @override
  ProtocolType get protocolType => ProtocolType.lgWebOs;

  @override
  RemoteCapabilities capabilitiesFor(RemoteDevice device) {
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
    WebSocket? ws;
    try {
      ws = await _openWebSocket(_wsUri(device));
      final completer = Completer<String?>();
      final reqId = 'reg_${++_msgCounter}';
      final sub = ws.listen(
        (raw) {
          final msg = jsonDecode(raw.toString()) as Map<String, dynamic>;
          if (msg['type'] == 'registered') {
            final payload = msg['payload'] as Map<String, dynamic>?;
            if (!completer.isCompleted) {
              completer.complete(payload?['client-key'] as String?);
            }
          } else if (msg['type'] == 'error') {
            if (!completer.isCompleted) {
              completer.completeError(
                ProtocolError(
                  code: ProtocolErrorCode.pairingRejected,
                  message: msg['error']?.toString() ?? 'LG webOS từ chối ghép đôi.',
                ),
              );
            }
          }
        },
        onError: (Object err) {
          if (!completer.isCompleted) completer.completeError(err);
        },
      );

      ws.add(jsonEncode(_registerPayload(reqId, device.pairingToken)));
      final key = await completer.future.timeout(const Duration(seconds: 15));
      await sub.cancel();
      return key;
    } on TimeoutException {
      throw const ProtocolError(
        code: ProtocolErrorCode.timeout,
        message: 'Hết thời gian chờ nhấn Cho phép trên TV/Máy chiếu LG.',
      );
    } on ProtocolError {
      rethrow;
    } on SocketException catch (e) {
      throw ProtocolError(
        code: ProtocolErrorCode.unreachable,
        message: 'Không kết nối được LG webOS: ${e.message}',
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
      final ws = await _openWebSocket(_wsUri(device));
      _ssapSocket = ws;
      _ssapSub = ws.listen(
        _handleSsapMessage,
        onError: (_) {},
        onDone: () {},
      );

      await _sendRegisterAndAwait(device.pairingToken);
      await _openPointerSocket();

      return RemoteSession(
        device: device,
        capabilities: capabilitiesFor(device),
      );
    } catch (e) {
      await disconnect();
      if (e is ProtocolError) rethrow;
      throw ProtocolError(
        code: ProtocolErrorCode.unreachable,
        message: 'Không thể kết nối LG webOS: $e',
      );
    }
  }

  @override
  Future<void> disconnect() async {
    await _ssapSub?.cancel();
    _ssapSub = null;
    await _pointerSocket?.close();
    _pointerSocket = null;
    await _ssapSocket?.close();
    _ssapSocket = null;
    for (final c in _pendingRequests.values) {
      if (!c.isCompleted) {
        c.completeError(
          const ProtocolError(
            code: ProtocolErrorCode.unreachable,
            message: 'Kết nối LG webOS đã đóng.',
          ),
        );
      }
    }
    _pendingRequests.clear();
  }

  @override
  Future<void> sendCommand(RemoteCommand command) async {
    if (_ssapSocket == null) {
      throw const ProtocolError(
        code: ProtocolErrorCode.unreachable,
        message: 'Chưa kết nối thiết bị LG webOS.',
      );
    }
    switch (command) {
      case RemoteCommand.powerToggle:
      case RemoteCommand.powerOff:
        await _sendSsapRequest('ssap://system/turnOff');
      case RemoteCommand.powerOn:
        await _sendSsapRequest('ssap://system/turnOn');
      case RemoteCommand.volumeUp:
        await _sendSsapRequest('ssap://audio/volumeUp');
      case RemoteCommand.volumeDown:
        await _sendSsapRequest('ssap://audio/volumeDown');
      case RemoteCommand.mute:
        await _sendSsapRequest('ssap://audio/setMute', payload: {'mute': true});
      case RemoteCommand.sourceInput:
        await _sendSsapRequest('ssap://tv/switchInput', payload: {'inputId': 'HDMI_1'});
      case RemoteCommand.dpadUp:
        await _sendPointerButton('UP');
      case RemoteCommand.dpadDown:
        await _sendPointerButton('DOWN');
      case RemoteCommand.dpadLeft:
        await _sendPointerButton('LEFT');
      case RemoteCommand.dpadRight:
        await _sendPointerButton('RIGHT');
      case RemoteCommand.dpadOk:
        await _sendPointerButton('ENTER');
      case RemoteCommand.back:
        await _sendPointerButton('BACK');
      case RemoteCommand.home:
        await _sendPointerButton('HOME');
    }
  }

  @override
  Future<void> sendText(String text) async {
    if (_ssapSocket == null) {
      throw const ProtocolError(
        code: ProtocolErrorCode.unreachable,
        message: 'Chưa kết nối thiết bị LG webOS.',
      );
    }
    await _sendSsapRequest(
      'ssap://com.webos.service.ime/insertText',
      payload: {'text': text, 'replace': 0},
    );
  }

  @override
  Future<void> movePointer({required double dx, required double dy}) async {
    final pointer = _pointerSocket;
    if (pointer == null) {
      throw const ProtocolError(
        code: ProtocolErrorCode.unreachable,
        message: 'Pointer socket LG webOS chưa sẵn sàng.',
      );
    }
    pointer.add('type:move\ndx:${dx.round()}\ndy:${dy.round()}\ndown:0\n\n');
  }

  @override
  Future<void> clickPointer() async {
    final pointer = _pointerSocket;
    if (pointer == null) {
      throw const ProtocolError(
        code: ProtocolErrorCode.unreachable,
        message: 'Pointer socket LG webOS chưa sẵn sàng.',
      );
    }
    pointer.add('type:click\n\n');
  }

  Future<void> _sendPointerButton(String name) async {
    final pointer = _pointerSocket;
    if (pointer == null) {
      throw const ProtocolError(
        code: ProtocolErrorCode.unreachable,
        message: 'Pointer socket LG webOS chưa sẵn sàng.',
      );
    }
    pointer.add('type:button\nname:$name\n\n');
  }

  Future<void> _sendRegisterAndAwait(String? clientKey) async {
    final id = 'reg_${++_msgCounter}';
    final completer = Completer<Map<String, dynamic>>();
    _pendingRequests[id] = completer;
    _ssapSocket!.add(jsonEncode(_registerPayload(id, clientKey)));
    await completer.future.timeout(const Duration(seconds: 5));
  }

  Future<void> _openPointerSocket() async {
    final response = await _sendSsapRequest(
      'ssap://com.webos.service.networkinput/getPointerInputSocket',
    );
    final payload = response['payload'] as Map<String, dynamic>?;
    final socketPath = payload?['socketPath'] as String?;
    if (socketPath != null && socketPath.isNotEmpty) {
      _pointerSocket = await _openWebSocket(Uri.parse(socketPath));
    }
  }

  Future<Map<String, dynamic>> _sendSsapRequest(
    String uri, {
    Map<String, dynamic>? payload,
  }) async {
    final id = 'req_${++_msgCounter}';
    final completer = Completer<Map<String, dynamic>>();
    _pendingRequests[id] = completer;
    _ssapSocket!.add(jsonEncode({
      'id': id,
      'type': 'request',
      'uri': uri,
      'payload': ?payload,
    }));
    return completer.future.timeout(const Duration(seconds: 4));
  }

  void _handleSsapMessage(dynamic raw) {
    final msg = jsonDecode(raw.toString()) as Map<String, dynamic>;
    final id = msg['id'] as String?;
    final type = msg['type'] as String?;
    if (id != null && _pendingRequests.containsKey(id)) {
      if (type == 'registered' || type == 'response') {
        _pendingRequests.remove(id)?.complete(msg);
      } else if (type == 'error') {
        _pendingRequests.remove(id)?.completeError(
              ProtocolError(
                code: ProtocolErrorCode.protocolFailure,
                message: msg['error']?.toString() ?? 'LG webOS error',
              ),
            );
      }
    }
  }

  Uri _wsUri(RemoteDevice device) {
    final scheme = device.port == 3001 ? 'wss' : 'ws';
    return Uri(scheme: scheme, host: device.ip, port: device.port);
  }

  Future<WebSocket> _openWebSocket(Uri uri) {
    final httpClient = HttpClient()
      ..connectionTimeout = const Duration(seconds: 3)
      ..badCertificateCallback = (cert, host, port) =>
          NetworkValidators.isPrivateLanIp(host, allowLoopback: true);
    return WebSocket.connect(uri.toString(), customClient: httpClient);
  }

  void _assertPrivateLanIp(String ip) {
    if (!NetworkValidators.isPrivateLanIp(ip, allowLoopback: true)) {
      throw const ProtocolError(
        code: ProtocolErrorCode.unreachable,
        message: 'Chỉ cho phép kết nối thiết bị LG webOS trong mạng LAN nội bộ.',
      );
    }
  }

  Map<String, dynamic> _registerPayload(String id, String? clientKey) {
    final validKey =
        (clientKey != null && clientKey.isNotEmpty) ? clientKey : null;
    return {
      'id': id,
      'type': 'register',
      'payload': {
        'forcePairing': false,
        'pairingType': 'PROMPT',
        'client-key': ?validKey,
        'manifest': {
          'manifestVersion': 1,
          'permissions': [
            'LAUNCH',
            'CONTROL_POWER',
            'CONTROL_AUDIO',
            'CONTROL_DISPLAY',
            'CONTROL_INPUT_TEXT',
            'CONTROL_MOUSE_AND_KEYBOARD',
            'READ_INPUT_DEVICE_LIST',
          ],
        },
      },
    };
  }
}
