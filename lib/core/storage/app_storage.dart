import 'dart:convert';

import 'package:online_remote/core/models/app_settings.dart';
import 'package:online_remote/core/models/remote_device.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Lưu trữ cục bộ danh sách thiết bị đã kết nối, pairing token và cài đặt app.
class AppStorage {
  AppStorage(this._prefs);

  static const String devicesStorageKey = 'online_remote_devices_v1';
  static const String settingsStorageKey = 'online_remote_settings_v1';

  final SharedPreferences _prefs;

  /// Đọc danh sách thiết bị; fallback an toàn về rỗng nếu dữ liệu JSON bị hỏng.
  List<RemoteDevice> loadDevices() {
    final raw = _prefs.getString(devicesStorageKey);
    if (raw == null || raw.isEmpty) return const [];
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! List) return const [];
      final result = <RemoteDevice>[];
      for (final item in decoded) {
        if (item is Map<String, dynamic>) {
          result.add(RemoteDevice.fromJson(item));
        } else if (item is Map) {
          result.add(RemoteDevice.fromJson(Map<String, dynamic>.from(item)));
        }
      }
      return result;
    } catch (_) {
      return const [];
    }
  }

  Future<void> saveDevices(List<RemoteDevice> devices) async {
    final encoded = jsonEncode(devices.map((d) => d.toJson()).toList());
    await _prefs.setString(devicesStorageKey, encoded);
  }

  /// Đọc cài đặt ứng dụng; trả mặc định nếu chưa lưu hoặc JSON hỏng.
  AppSettings loadSettings() {
    final raw = _prefs.getString(settingsStorageKey);
    if (raw == null || raw.isEmpty) return const AppSettings();
    try {
      final decoded = jsonDecode(raw);
      if (decoded is Map<String, dynamic>) {
        return AppSettings.fromJson(decoded);
      }
      if (decoded is Map) {
        return AppSettings.fromJson(Map<String, dynamic>.from(decoded));
      }
      return const AppSettings();
    } catch (_) {
      return const AppSettings();
    }
  }

  Future<void> saveSettings(AppSettings settings) async {
    await _prefs.setString(settingsStorageKey, jsonEncode(settings.toJson()));
  }
}
