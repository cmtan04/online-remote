import 'package:flutter/material.dart';
import 'package:online_remote/app/app.dart';
import 'package:online_remote/core/haptics/haptic_service.dart';
import 'package:online_remote/core/network/wifi_info_service.dart';
import 'package:online_remote/core/storage/app_storage.dart';
import 'package:online_remote/protocols/demo/demo_driver.dart';
import 'package:online_remote/protocols/discovery/lan_discovery_service.dart';
import 'package:online_remote/protocols/discovery/wake_on_lan.dart';
import 'package:online_remote/protocols/registry/protocol_registry.dart';
import 'package:shared_preferences/shared_preferences.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final prefs = await SharedPreferences.getInstance();
  final storage = AppStorage(prefs);
  final settings = storage.loadSettings();
  final demoDriver = DemoDriver();

  runApp(
    OnlineRemoteApp(
      storage: storage,
      haptics: HapticService(enabled: settings.hapticEnabled),
      wifiInfo: WifiInfoService(),
      demoDriver: demoDriver,
      registry: ProtocolRegistry.withDefaults(demoDriver: demoDriver),
      discovery: LanDiscoveryService(),
      wol: WakeOnLanService(),
    ),
  );
}
