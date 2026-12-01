import 'dart:io';
import 'dart:typed_data';

import 'package:online_remote/core/models/protocol_error.dart';
import 'package:online_remote/core/utils/network_validators.dart';

/// Gửi gói Wake-on-LAN Magic Packet qua UDP port 9 để đánh thức TV/máy chiếu.
class WakeOnLanService {
  static Uint8List buildMagicPacket(String macAddress) {
    final normalized = NetworkValidators.normalizeMac(macAddress);
    if (normalized == null) {
      throw const ProtocolError(
        code: ProtocolErrorCode.protocolFailure,
        message: 'Địa chỉ MAC không hợp lệ cho Wake-on-LAN.',
      );
    }

    final macBytes = normalized
        .split(':')
        .map((hex) => int.parse(hex, radix: 16))
        .toList(growable: false);

    final packet = Uint8List(6 + 16 * 6);
    for (var i = 0; i < 6; i++) {
      packet[i] = 0xFF;
    }
    for (var rep = 0; rep < 16; rep++) {
      final offset = 6 + rep * 6;
      for (var j = 0; j < 6; j++) {
        packet[offset + j] = macBytes[j];
      }
    }
    return packet;
  }

  Future<void> sendMagicPacket(
    String macAddress, {
    InternetAddress? target,
    int port = 9,
  }) async {
    final packet = buildMagicPacket(macAddress);
    final destination = target ?? InternetAddress('255.255.255.255');
    RawDatagramSocket? socket;
    try {
      socket = await RawDatagramSocket.bind(InternetAddress.anyIPv4, 0);
      socket.broadcastEnabled = true;
      socket.send(packet, destination, port);
    } on SocketException catch (e) {
      throw ProtocolError(
        code: ProtocolErrorCode.unreachable,
        message: 'Không gửi được gói Wake-on-LAN: ${e.message}',
      );
    } finally {
      socket?.close();
    }
  }
}
