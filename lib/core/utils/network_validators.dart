import 'package:online_remote/core/models/remote_device.dart';

/// Các hàm kiểm tra tính hợp lệ và chuẩn hóa thông số mạng LAN.
abstract final class NetworkValidators {
  /// Kiểm tra định dạng IPv4 hợp lệ (4 octet từ 0..255).
  static bool isValidIpv4(String input) {
    final trimmed = input.trim();
    final parts = trimmed.split('.');
    if (parts.length != 4) return false;
    for (final part in parts) {
      if (part.isEmpty || part.length > 3) return false;
      final value = int.tryParse(part);
      if (value == null || value < 0 || value > 255) return false;
      if (part.length > 1 && part.startsWith('0')) return false;
    }
    return true;
  }

  /// Chỉ chấp nhận dải IP mạng nội bộ RFC1918 / link-local (và loopback khi test).
  static bool isPrivateLanIp(String input, {bool allowLoopback = false}) {
    if (!isValidIpv4(input)) return false;
    final octets = input.trim().split('.').map(int.parse).toList();
    final a = octets[0];
    final b = octets[1];

    if (a == 127) return allowLoopback;
    if (a == 10) return true;
    if (a == 192 && b == 168) return true;
    if (a == 172 && b >= 16 && b <= 31) return true;
    if (a == 169 && b == 254) return true;
    return false;
  }

  /// Chuẩn hóa địa chỉ MAC sang dạng `AA:BB:CC:DD:EE:FF` hoặc trả null nếu sai.
  static String? normalizeMac(String? raw) {
    if (raw == null) return null;
    final hex = raw.replaceAll(RegExp(r'[:\-\s]'), '').toUpperCase();
    if (hex.length != 12 || !RegExp(r'^[0-9A-F]{12}$').hasMatch(hex)) {
      return null;
    }
    final groups = <String>[];
    for (var i = 0; i < 12; i += 2) {
      groups.add(hex.substring(i, i + 2));
    }
    return groups.join(':');
  }

  /// Cổng mặc định theo từng giao thức.
  static int defaultPortForProtocol(ProtocolType protocol) {
    switch (protocol) {
      case ProtocolType.lgWebOs:
        return 3000;
      case ProtocolType.samsungTizen:
        return 8002;
      case ProtocolType.androidTv:
        return 6466;
      case ProtocolType.roku:
        return 8060;
      case ProtocolType.pjlink:
        return 4352;
      case ProtocolType.demo:
        return 0;
    }
  }

  /// Bộ năng lực mặc định chuẩn cho mỗi giao thức.
  static RemoteCapabilities defaultCapabilitiesForProtocol(
    ProtocolType protocol,
  ) {
    switch (protocol) {
      case ProtocolType.lgWebOs:
        return const RemoteCapabilities(
          hasPower: true,
          hasVolume: true,
          hasDpad: true,
          hasKeyboard: true,
          touchpadMode: TouchpadMode.nativePointer,
          hasInputSource: true,
          supportsWakeOnLan: true,
        );
      case ProtocolType.samsungTizen:
        return const RemoteCapabilities(
          hasPower: true,
          hasVolume: true,
          hasDpad: true,
          hasKeyboard: true,
          touchpadMode: TouchpadMode.gestureSwipe,
          hasInputSource: true,
          supportsWakeOnLan: true,
        );
      case ProtocolType.androidTv:
        return const RemoteCapabilities(
          hasPower: true,
          hasVolume: true,
          hasDpad: true,
          hasKeyboard: true,
          touchpadMode: TouchpadMode.gestureSwipe,
          hasInputSource: true,
          supportsWakeOnLan: false,
        );
      case ProtocolType.roku:
        return const RemoteCapabilities(
          hasPower: true,
          hasVolume: true,
          hasDpad: true,
          hasKeyboard: true,
          touchpadMode: TouchpadMode.gestureSwipe,
          hasInputSource: true,
          supportsWakeOnLan: false,
        );
      case ProtocolType.pjlink:
        return const RemoteCapabilities(
          hasPower: true,
          hasVolume: false,
          hasDpad: false,
          hasKeyboard: false,
          touchpadMode: TouchpadMode.none,
          hasInputSource: true,
          supportsWakeOnLan: false,
        );
      case ProtocolType.demo:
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
  }

  /// Nhãn tiếng Việt hiển thị tên giao thức cho người dùng.
  static String protocolDisplayName(ProtocolType protocol) {
    switch (protocol) {
      case ProtocolType.lgWebOs:
        return 'LG webOS';
      case ProtocolType.samsungTizen:
        return 'Samsung Tizen';
      case ProtocolType.androidTv:
        return 'Android TV / Google TV';
      case ProtocolType.roku:
        return 'Roku ECP';
      case ProtocolType.pjlink:
        return 'PJLink (Máy chiếu)';
      case ProtocolType.demo:
        return 'Demo (Giả lập)';
    }
  }
}
