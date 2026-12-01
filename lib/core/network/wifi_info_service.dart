import 'dart:io';

import 'package:network_info_plus/network_info_plus.dart';
import 'package:online_remote/core/utils/network_validators.dart';

/// Trạng thái mạng Wi-Fi/LAN hiện tại của điện thoại.
class NetworkStatusInfo {
  const NetworkStatusInfo({
    this.wifiName,
    this.localIp,
  });

  final String? wifiName;
  final String? localIp;

  bool get isOnPrivateLan =>
      localIp != null && NetworkValidators.isPrivateLanIp(localIp!);
}

/// Đọc tên Wi-Fi và IP nội bộ để hiển thị trên Menu chính & Cài đặt.
class WifiInfoService {
  WifiInfoService({NetworkInfo? networkInfo})
      : _networkInfo = networkInfo ?? NetworkInfo();

  final NetworkInfo _networkInfo;

  Future<NetworkStatusInfo> readStatus() async {
    String? wifiName;
    String? localIp;

    try {
      final rawName = await _networkInfo.getWifiName();
      wifiName = rawName?.replaceAll('"', '').trim();
      if (wifiName != null && wifiName.isEmpty) wifiName = null;
    } catch (_) {
      wifiName = null;
    }

    try {
      localIp = await _networkInfo.getWifiIP();
    } catch (_) {
      localIp = null;
    }

    if (localIp == null || !NetworkValidators.isValidIpv4(localIp)) {
      localIp = await _fallbackLocalIpv4();
    }

    return NetworkStatusInfo(wifiName: wifiName, localIp: localIp);
  }

  Future<String?> _fallbackLocalIpv4() async {
    try {
      final interfaces = await NetworkInterface.list(
        type: InternetAddressType.IPv4,
        includeLoopback: false,
      );
      for (final iface in interfaces) {
        for (final addr in iface.addresses) {
          if (NetworkValidators.isPrivateLanIp(addr.address)) {
            return addr.address;
          }
        }
      }
    } catch (_) {
      return null;
    }
    return null;
  }
}
