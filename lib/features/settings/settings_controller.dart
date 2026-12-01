import 'package:flutter/foundation.dart';
import 'package:online_remote/core/haptics/haptic_service.dart';
import 'package:online_remote/core/models/app_settings.dart';
import 'package:online_remote/core/models/remote_device.dart';
import 'package:online_remote/core/network/wifi_info_service.dart';
import 'package:online_remote/core/storage/app_storage.dart';

/// Quản lý trạng thái màn hình Cài đặt (rung, chế độ Demo, thiết bị đã lưu, Wi-Fi).
class SettingsController extends ChangeNotifier {
  SettingsController({
    required this._storage,
    required this._haptics,
    required this._wifiInfo,
  });

  final AppStorage _storage;
  final HapticService _haptics;
  final WifiInfoService _wifiInfo;

  AppSettings _settings = const AppSettings();
  List<RemoteDevice> _savedDevices = const [];
  NetworkStatusInfo? _networkStatus;
  bool _isLoading = false;

  AppSettings get settings => _settings;
  List<RemoteDevice> get savedDevices => _savedDevices;
  NetworkStatusInfo? get networkStatus => _networkStatus;
  bool get isLoading => _isLoading;

  Future<void> load() async {
    _isLoading = true;
    notifyListeners();
    _settings = _storage.loadSettings();
    _haptics.enabled = _settings.hapticEnabled;
    _savedDevices = _storage.loadDevices();
    _networkStatus = await _wifiInfo.readStatus();
    _isLoading = false;
    notifyListeners();
  }

  Future<void> toggleHaptic(bool enabled) async {
    _settings = _settings.copyWith(hapticEnabled: enabled);
    _haptics.enabled = enabled;
    await _storage.saveSettings(_settings);
    notifyListeners();
  }

  Future<void> toggleDemoMode(bool enabled) async {
    _settings = _settings.copyWith(demoModeEnabled: enabled);
    await _storage.saveSettings(_settings);
    notifyListeners();
  }

  Future<void> renameDevice(String id, String newName) async {
    final trimmed = newName.trim();
    if (trimmed.isEmpty) return;
    _savedDevices = _savedDevices
        .map((d) => d.id == id ? d.copyWith(name: trimmed) : d)
        .toList(growable: false);
    await _storage.saveDevices(_savedDevices);
    notifyListeners();
  }

  Future<void> deleteDevice(String id) async {
    _savedDevices =
        _savedDevices.where((d) => d.id != id).toList(growable: false);
    await _storage.saveDevices(_savedDevices);
    if (_settings.lastDeviceId == id) {
      _settings = _settings.copyWith(clearLastDeviceId: true);
      await _storage.saveSettings(_settings);
    }
    notifyListeners();
  }
}
