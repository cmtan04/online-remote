import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:online_remote/core/models/remote_device.dart';
import 'package:online_remote/core/network/wifi_info_service.dart';
import 'package:online_remote/core/storage/app_storage.dart';
import 'package:online_remote/core/utils/network_validators.dart';
import 'package:online_remote/protocols/demo/demo_driver.dart';
import 'package:online_remote/protocols/discovery/lan_discovery_service.dart';
import 'package:online_remote/protocols/discovery/wake_on_lan.dart';
import 'package:online_remote/protocols/registry/protocol_registry.dart';

/// Điều phối danh sách thiết bị đã kết nối, probe trạng thái song song có giới hạn, quét LAN và thêm thủ công.
class DeviceListController extends ChangeNotifier {
  DeviceListController({
    required this._storage,
    required this._registry,
    required this._demoDriver,
    required this._discovery,
    required this._wol,
    required this._wifiInfo,
    this.maxConcurrentProbes = 5,
    this.probeTimeout = const Duration(milliseconds: 1500),
    this.allowLoopback = false,
  });

  final AppStorage _storage;
  final ProtocolRegistry _registry;
  final DemoDriver _demoDriver;
  final LanDiscoveryService _discovery;
  final WakeOnLanService _wol;
  final WifiInfoService _wifiInfo;
  final int maxConcurrentProbes;
  final Duration probeTimeout;
  final bool allowLoopback;

  List<DeviceWithStatus> _devices = const [];
  List<DiscoveredDevice> _discovered = const [];
  bool _isProbing = false;
  bool _isScanning = false;
  String? _errorMessage;

  List<DeviceWithStatus> get devices => _devices;
  List<DiscoveredDevice> get discovered => _discovered;
  bool get isProbing => _isProbing;
  bool get isScanning => _isScanning;
  String? get errorMessage => _errorMessage;
  bool get isDemoProjectorOnline => _demoDriver.isProjectorOnline;

  Future<void> loadAndProbeDevices() async {
    _errorMessage = null;
    final settings = _storage.loadSettings();
    final saved = _storage.loadDevices();
    final combined = <RemoteDevice>[
      if (settings.demoModeEnabled) ...DemoDriver.seedDevices(),
      ...saved,
    ];

    _devices = combined
        .map(
          (d) => DeviceWithStatus(
            device: d,
            availability: DeviceAvailability.checking,
          ),
        )
        .toList(growable: false);
    _isProbing = combined.isNotEmpty;
    notifyListeners();

    if (combined.isEmpty) return;

    var cursor = 0;
    final workerCount = combined.length < maxConcurrentProbes
        ? combined.length
        : maxConcurrentProbes;
    final updated = List<DeviceWithStatus>.from(_devices);

    Future<void> worker() async {
      while (cursor < combined.length) {
        final idx = cursor++;
        final target = combined[idx];
        DeviceAvailability availability;
        try {
          final driver = _registry.driverFor(target.protocol);
          availability = await driver.probeStatus(target, timeout: probeTimeout);
        } catch (_) {
          availability = DeviceAvailability.unreachable;
        }
        updated[idx] = DeviceWithStatus(
          device: target,
          availability: availability,
          lastCheckedAt: DateTime.now(),
        );
        _devices = List<DeviceWithStatus>.unmodifiable(updated);
        notifyListeners();
      }
    }

    await Future.wait(List.generate(workerCount, (_) => worker()));
    _isProbing = false;
    notifyListeners();
  }

  Future<void> toggleDemoProjectorOnline(bool online) async {
    _demoDriver.setProjectorOnline(online);
    _devices = _devices.map((item) {
      if (item.device.id == DemoDriver.demoProjectorId) {
        return item.copyWith(
          availability: online
              ? DeviceAvailability.controllable
              : DeviceAvailability.unreachable,
          lastCheckedAt: DateTime.now(),
        );
      }
      return item;
    }).toList(growable: false);
    notifyListeners();
  }

  Future<DeviceWithStatus> addManualDevice({
    required String name,
    required String ip,
    required int port,
    required DeviceType deviceType,
    required ProtocolType protocol,
    String? macAddress,
  }) async {
    final trimmedIp = ip.trim();
    if (!NetworkValidators.isPrivateLanIp(trimmedIp, allowLoopback: allowLoopback)) {
      throw ArgumentError.value(
        ip,
        'ip',
        'Địa chỉ IP không hợp lệ hoặc không thuộc mạng LAN nội bộ.',
      );
    }

    final normalizedMac = NetworkValidators.normalizeMac(macAddress);
    if (macAddress != null &&
        macAddress.trim().isNotEmpty &&
        normalizedMac == null) {
      throw ArgumentError.value(
        macAddress,
        'macAddress',
        'Địa chỉ MAC không đúng định dạng AA:BB:CC:DD:EE:FF.',
      );
    }

    final device = RemoteDevice(
      id: '${protocol.name}-${DateTime.now().microsecondsSinceEpoch}',
      name: name.trim().isEmpty ? '$trimmedIp ($deviceType)' : name.trim(),
      ip: trimmedIp,
      port: port,
      deviceType: deviceType,
      protocol: protocol,
      macAddress: normalizedMac,
      capabilities: NetworkValidators.defaultCapabilitiesForProtocol(protocol),
    );

    final current = _storage.loadDevices();
    await _storage.saveDevices([...current, device]);

    DeviceAvailability availability;
    try {
      availability = await _registry
          .driverFor(protocol)
          .probeStatus(device, timeout: probeTimeout);
    } catch (_) {
      availability = DeviceAvailability.unreachable;
    }

    await loadAndProbeDevices();
    return DeviceWithStatus(
      device: device,
      availability: availability,
      lastCheckedAt: DateTime.now(),
    );
  }

  Future<void> addDiscoveredDevice(DiscoveredDevice discovered) async {
    final saved = _storage.loadDevices();
    final alreadyExists = saved.any(
      (d) => d.ip == discovered.ip && d.protocol == discovered.protocol,
    );
    if (alreadyExists) {
      await loadAndProbeDevices();
      return;
    }
    await addManualDevice(
      name: discovered.name,
      ip: discovered.ip,
      port: discovered.port,
      deviceType: discovered.deviceType,
      protocol: discovered.protocol,
    );
  }

  Future<RemoteDevice> pairDevice(RemoteDevice device, {String? pin}) async {
    final token = await _registry.driverFor(device.protocol).pair(device, pin: pin);
    final updated = device.copyWith(pairingToken: token ?? device.pairingToken);
    if (!updated.isDemo) {
      final list = _storage.loadDevices();
      final next = list
          .map((d) => d.id == updated.id ? updated : d)
          .toList(growable: false);
      await _storage.saveDevices(next);
    }
    await loadAndProbeDevices();
    return updated;
  }

  Future<void> scanLan() async {
    _isScanning = true;
    _errorMessage = null;
    notifyListeners();
    try {
      final net = await _wifiInfo.readStatus();
      _discovered = await _discovery.scanAll(localIp: net.localIp);
    } catch (e) {
      _errorMessage = 'Lỗi khi quét mạng Wi-Fi: $e';
    } finally {
      _isScanning = false;
      notifyListeners();
    }
  }

  Future<void> sendWakeOnLan(RemoteDevice device) async {
    final mac = device.macAddress;
    if (mac == null) {
      throw ArgumentError('Thiết bị chưa có địa chỉ MAC cho Wake-on-LAN.');
    }
    await _wol.sendMagicPacket(mac);
  }

  Future<void> deleteDevice(String id) async {
    final saved = _storage.loadDevices().where((d) => d.id != id).toList();
    await _storage.saveDevices(saved);
    final settings = _storage.loadSettings();
    if (settings.lastDeviceId == id) {
      await _storage.saveSettings(settings.copyWith(clearLastDeviceId: true));
    }
    await loadAndProbeDevices();
  }
}
