import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:multicast_dns/multicast_dns.dart';
import 'package:online_remote/core/models/remote_device.dart';
import 'package:online_remote/core/utils/network_validators.dart';

/// Thiết bị được phát hiện tự động trong mạng Wi-Fi/LAN.
class DiscoveredDevice {
  const DiscoveredDevice({
    required this.name,
    required this.ip,
    required this.port,
    required this.deviceType,
    required this.protocol,
  });

  final String name;
  final String ip;
  final int port;
  final DeviceType deviceType;
  final ProtocolType protocol;
}

/// Quét thiết bị TV & Máy chiếu trong LAN bằng SSDP, mDNS và TCP 4352 (PJLink).
class LanDiscoveryService {
  Future<List<DiscoveredDevice>> scanAll({
    String? localIp,
    Duration timeout = const Duration(seconds: 3),
  }) async {
    final results = <String, DiscoveredDevice>{};

    final ssdpFuture = _scanSsdp(timeout).then((list) {
      for (final d in list) {
        results['${d.ip}:${d.protocol.name}'] = d;
      }
    });

    final mdnsFuture = _scanMdns(timeout).then((list) {
      for (final d in list) {
        results['${d.ip}:${d.protocol.name}'] = d;
      }
    });

    final pjlinkFuture = (localIp != null && NetworkValidators.isPrivateLanIp(localIp))
        ? _scanPjLinkSubnet(localIp).then((list) {
            for (final d in list) {
              results['${d.ip}:${d.protocol.name}'] = d;
            }
          })
        : Future<void>.value();

    await Future.wait([ssdpFuture, mdnsFuture, pjlinkFuture]);
    return results.values.toList(growable: false);
  }

  Future<List<DiscoveredDevice>> _scanSsdp(Duration timeout) async {
    final found = <DiscoveredDevice>[];
    RawDatagramSocket? socket;
    try {
      socket = await RawDatagramSocket.bind(InternetAddress.anyIPv4, 0);
      socket.broadcastEnabled = true;
      final ssdpAddr = InternetAddress('239.255.255.250');

      const targets = [
        'urn:lge-com:service:webos-second-screen:1',
        'urn:samsung.com:device:RemoteControlReceiver:1',
        'roku:ecp',
        'ssdp:all',
      ];

      for (final st in targets) {
        final msg = 'M-SEARCH * HTTP/1.1\r\n'
            'HOST: 239.255.255.250:1900\r\n'
            'MAN: "ssdp:discover"\r\n'
            'MX: 2\r\n'
            'ST: $st\r\n\r\n';
        socket.send(utf8.encode(msg), ssdpAddr, 1900);
      }

      final sub = socket.listen((event) {
        if (event != RawSocketEvent.read) return;
        final datagram = socket?.receive();
        if (datagram == null) return;
        final payload = utf8.decode(datagram.data, allowMalformed: true);
        final ip = datagram.address.address;
        final upper = payload.toUpperCase();
        if (upper.contains('WEBOS') || upper.contains('LGE')) {
          found.add(DiscoveredDevice(
            name: 'LG webOS ($ip)',
            ip: ip,
            port: 3000,
            deviceType: DeviceType.tv,
            protocol: ProtocolType.lgWebOs,
          ));
        } else if (upper.contains('SAMSUNG')) {
          found.add(DiscoveredDevice(
            name: 'Samsung TV ($ip)',
            ip: ip,
            port: 8002,
            deviceType: DeviceType.tv,
            protocol: ProtocolType.samsungTizen,
          ));
        } else if (upper.contains('ROKU')) {
          found.add(DiscoveredDevice(
            name: 'Roku ($ip)',
            ip: ip,
            port: 8060,
            deviceType: DeviceType.tv,
            protocol: ProtocolType.roku,
          ));
        }
      });

      await Future<void>.delayed(timeout);
      await sub.cancel();
    } catch (_) {
      // Môi trường không có multicast hoặc bị chặn firewall sẽ bỏ qua êm ái.
    } finally {
      socket?.close();
    }
    return found;
  }

  Future<List<DiscoveredDevice>> _scanMdns(Duration timeout) async {
    final found = <DiscoveredDevice>[];
    final client = MDnsClient();
    try {
      await client.start();
      final ptrStream = client
          .lookup<PtrResourceRecord>(
            ResourceRecordQuery.serverPointer('_androidtvremote2._tcp.local'),
          )
          .timeout(timeout, onTimeout: (sink) => sink.close());

      await for (final ptr in ptrStream) {
        await for (final srv in client
            .lookup<SrvResourceRecord>(
              ResourceRecordQuery.service(ptr.domainName),
            )
            .timeout(const Duration(milliseconds: 600),
                onTimeout: (s) => s.close())) {
          await for (final ipRec in client
              .lookup<IPAddressResourceRecord>(
                ResourceRecordQuery.addressIPv4(srv.target),
              )
              .timeout(const Duration(milliseconds: 600),
                  onTimeout: (s) => s.close())) {
            found.add(DiscoveredDevice(
              name: ptr.domainName.split('.').first,
              ip: ipRec.address.address,
              port: srv.port,
              deviceType: DeviceType.tv,
              protocol: ProtocolType.androidTv,
            ));
          }
        }
      }
    } catch (_) {
      // Bỏ qua nếu nền tảng chưa cấp quyền multicast/mDNS.
    } finally {
      client.stop();
    }
    return found;
  }

  Future<List<DiscoveredDevice>> _scanPjLinkSubnet(String localIp) async {
    final parts = localIp.split('.');
    if (parts.length != 4) return const [];
    final prefix = '${parts[0]}.${parts[1]}.${parts[2]}';
    final selfLast = int.tryParse(parts[3]);
    final hosts = <String>[
      for (var i = 1; i <= 254; i++)
        if (i != selfLast) '$prefix.$i',
    ];

    final found = <DiscoveredDevice>[];
    var cursor = 0;
    const workerCount = 24;

    Future<void> worker() async {
      while (cursor < hosts.length) {
        final ip = hosts[cursor++];
        Socket? s;
        try {
          s = await Socket.connect(
            ip,
            4352,
            timeout: const Duration(milliseconds: 350),
          );
          found.add(DiscoveredDevice(
            name: 'Máy chiếu PJLink ($ip)',
            ip: ip,
            port: 4352,
            deviceType: DeviceType.projector,
            protocol: ProtocolType.pjlink,
          ));
        } catch (_) {
          // Không có cổng PJLink mở tại IP này.
        } finally {
          await s?.close();
        }
      }
    }

    await Future.wait(List.generate(workerCount, (_) => worker()));
    return found;
  }
}
