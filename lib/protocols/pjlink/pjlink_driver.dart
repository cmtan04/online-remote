import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:online_remote/core/models/protocol_error.dart';
import 'package:online_remote/core/models/remote_device.dart';
import 'package:online_remote/protocols/base/remote_driver.dart';

/// Driver điều khiển máy chiếu chuẩn PJLink Class 1/2 (TCP port 4352).
class PjLinkDriver implements RemoteDriver {
  Socket? _socket;
  RemoteDevice? _device;
  String? _salt;
  bool _powerOnState = true;
  StreamSubscription<String>? _sub;
  final StringBuffer _lineBuffer = StringBuffer();
  final List<String> _lineQueue = <String>[];
  Completer<String>? _pendingLine;

  @override
  ProtocolType get protocolType => ProtocolType.pjlink;

  @override
  RemoteCapabilities capabilitiesFor(RemoteDevice device) {
    return const RemoteCapabilities(
      hasPower: true,
      hasVolume: false,
      hasDpad: false,
      hasKeyboard: false,
      touchpadMode: TouchpadMode.none,
      hasInputSource: true,
      supportsWakeOnLan: false,
    );
  }

  @override
  Future<DeviceAvailability> probeStatus(
    RemoteDevice device, {
    Duration timeout = const Duration(milliseconds: 1500),
  }) async {
    Socket? socket;
    try {
      socket = await Socket.connect(device.ip, device.port, timeout: timeout);
      final greeting = await _readSingleCrLine(socket, timeout);
      if (greeting.startsWith('PJLINK 0')) {
        return DeviceAvailability.controllable;
      }
      if (greeting.startsWith('PJLINK 1')) {
        return (device.pairingToken == null || device.pairingToken!.isEmpty)
            ? DeviceAvailability.pairingRequired
            : DeviceAvailability.controllable;
      }
      return DeviceAvailability.unreachable;
    } on SocketException {
      return DeviceAvailability.unreachable;
    } on TimeoutException {
      return DeviceAvailability.unreachable;
    } finally {
      await socket?.close();
    }
  }

  @override
  Future<RemoteSession> connect(RemoteDevice device) async {
    await disconnect();
    try {
      final socket = await Socket.connect(
        device.ip,
        device.port,
        timeout: const Duration(seconds: 3),
      );
      _socket = socket;
      _device = device;
      _attachReader(socket);

      final greeting = await _nextLine(const Duration(seconds: 3));
      if (greeting.startsWith('PJLINK 1 ')) {
        _salt = greeting.substring('PJLINK 1 '.length).trim();
      } else if (greeting.startsWith('PJLINK 0')) {
        _salt = null;
      } else {
        throw ProtocolError(
          code: ProtocolErrorCode.protocolFailure,
          message: 'Phản hồi chào PJLink không hợp lệ: $greeting',
        );
      }

      return RemoteSession(
        device: device,
        capabilities: capabilitiesFor(device),
      );
    } on ProtocolError {
      await disconnect();
      rethrow;
    } on SocketException catch (e) {
      await disconnect();
      throw ProtocolError(
        code: ProtocolErrorCode.unreachable,
        message: 'Không kết nối được máy chiếu PJLink: ${e.message}',
      );
    } on TimeoutException {
      await disconnect();
      throw const ProtocolError(
        code: ProtocolErrorCode.timeout,
        message: 'Hết thời gian chờ máy chiếu PJLink.',
      );
    }
  }

  @override
  Future<String?> pair(RemoteDevice device, {String? pin}) async {
    // Với PJLink 1, PIN chính là mật khẩu máy chiếu lưu vào pairingToken.
    return pin;
  }

  @override
  Future<void> disconnect() async {
    await _sub?.cancel();
    _sub = null;
    await _socket?.close();
    _socket = null;
    _device = null;
    _salt = null;
    _lineBuffer.clear();
    _lineQueue.clear();
    if (_pendingLine != null && !_pendingLine!.isCompleted) {
      _pendingLine!.completeError(
        const ProtocolError(
          code: ProtocolErrorCode.unreachable,
          message: 'Đã ngắt kết nối PJLink.',
        ),
      );
    }
    _pendingLine = null;
  }

  @override
  Future<void> sendCommand(RemoteCommand command) async {
    final socket = _socket;
    final device = _device;
    if (socket == null || device == null) {
      throw const ProtocolError(
        code: ProtocolErrorCode.unreachable,
        message: 'Chưa kết nối tới máy chiếu PJLink.',
      );
    }

    final payload = _mapCommand(command);
    final authPrefix = _buildAuthPrefix(device.pairingToken ?? '');
    socket.write('$authPrefix$payload\r');
    await socket.flush();

    final response = await _nextLine(const Duration(seconds: 3));
    if (response.contains('ERRA')) {
      throw const ProtocolError(
        code: ProtocolErrorCode.authFailed,
        message: 'Sai mật khẩu PJLink.',
      );
    }
    if (response.contains('ERR')) {
      throw ProtocolError(
        code: ProtocolErrorCode.protocolFailure,
        message: 'Máy chiếu PJLink báo lỗi: $response',
      );
    }
  }

  @override
  Future<void> sendText(String text) async {
    throw const ProtocolError(
      code: ProtocolErrorCode.unsupportedCommand,
      message: 'PJLink không hỗ trợ nhập bàn phím.',
    );
  }

  @override
  Future<void> movePointer({required double dx, required double dy}) async {
    throw const ProtocolError(
      code: ProtocolErrorCode.unsupportedCommand,
      message: 'PJLink không hỗ trợ chuột ảo.',
    );
  }

  @override
  Future<void> clickPointer() async {
    throw const ProtocolError(
      code: ProtocolErrorCode.unsupportedCommand,
      message: 'PJLink không hỗ trợ chuột ảo.',
    );
  }

  String _buildAuthPrefix(String password) {
    final salt = _salt;
    if (salt == null || salt.isEmpty) return '';
    return md5.convert(utf8.encode('$salt$password')).toString();
  }

  String _mapCommand(RemoteCommand command) {
    switch (command) {
      case RemoteCommand.powerOn:
        _powerOnState = true;
        return '%1POWR 1';
      case RemoteCommand.powerOff:
        _powerOnState = false;
        return '%1POWR 0';
      case RemoteCommand.powerToggle:
        _powerOnState = !_powerOnState;
        return _powerOnState ? '%1POWR 1' : '%1POWR 0';
      case RemoteCommand.sourceInput:
        return '%1INPT 31';
      case RemoteCommand.volumeUp:
        return '%2SVOL 1';
      case RemoteCommand.volumeDown:
        return '%2SVOL 2';
      case RemoteCommand.mute:
        return '%2SMUT 31';
      case RemoteCommand.dpadUp:
      case RemoteCommand.dpadDown:
      case RemoteCommand.dpadLeft:
      case RemoteCommand.dpadRight:
      case RemoteCommand.dpadOk:
      case RemoteCommand.back:
      case RemoteCommand.home:
        throw ProtocolError(
          code: ProtocolErrorCode.unsupportedCommand,
          message: 'PJLink không hỗ trợ phím ${command.name}.',
        );
    }
  }

  void _attachReader(Socket socket) {
    _sub = utf8.decoder.bind(socket).listen(
      (chunk) {
        for (var i = 0; i < chunk.length; i++) {
          final code = chunk.codeUnitAt(i);
          if (code == 13 || code == 10) {
            final line = _lineBuffer.toString();
            _lineBuffer.clear();
            if (line.isEmpty) continue;
            if (_pendingLine != null && !_pendingLine!.isCompleted) {
              _pendingLine!.complete(line);
              _pendingLine = null;
            } else {
              _lineQueue.add(line);
            }
          } else {
            _lineBuffer.writeCharCode(code);
          }
        }
      },
      onError: (Object err) {
        if (_pendingLine != null && !_pendingLine!.isCompleted) {
          _pendingLine!.completeError(err);
          _pendingLine = null;
        }
      },
      onDone: () {
        if (_pendingLine != null && !_pendingLine!.isCompleted) {
          _pendingLine!.completeError(
            const ProtocolError(
              code: ProtocolErrorCode.unreachable,
              message: 'Máy chiếu PJLink đã đóng kết nối.',
            ),
          );
          _pendingLine = null;
        }
      },
    );
  }

  Future<String> _nextLine(Duration timeout) {
    if (_lineQueue.isNotEmpty) {
      return Future.value(_lineQueue.removeAt(0));
    }
    final completer = Completer<String>();
    _pendingLine = completer;
    return completer.future.timeout(timeout);
  }

  Future<String> _readSingleCrLine(Socket socket, Duration timeout) {
    final completer = Completer<String>();
    final buf = StringBuffer();
    late final StreamSubscription<String> sub;
    sub = utf8.decoder.bind(socket).listen(
      (chunk) {
        for (var i = 0; i < chunk.length; i++) {
          final code = chunk.codeUnitAt(i);
          if (code == 13 || code == 10) {
            if (!completer.isCompleted && buf.isNotEmpty) {
              completer.complete(buf.toString());
              sub.cancel();
              return;
            }
          } else {
            buf.writeCharCode(code);
          }
        }
      },
      onError: (Object err) {
        if (!completer.isCompleted) completer.completeError(err);
      },
      onDone: () {
        if (!completer.isCompleted) {
          completer.complete(buf.toString());
        }
      },
    );
    return completer.future.timeout(timeout, onTimeout: () {
      sub.cancel();
      throw TimeoutException('PJLink greeting timeout');
    });
  }
}
