import 'package:flutter/material.dart';
import 'package:online_remote/app/routes.dart';
import 'package:online_remote/app/theme.dart';
import 'package:online_remote/core/haptics/haptic_service.dart';
import 'package:online_remote/core/network/wifi_info_service.dart';
import 'package:online_remote/core/storage/app_storage.dart';
import 'package:online_remote/features/connect/connect_screen.dart';
import 'package:online_remote/features/connect/device_list_controller.dart';
import 'package:online_remote/features/home/home_menu_screen.dart';
import 'package:online_remote/features/remote/remote_controller.dart';
import 'package:online_remote/features/remote/remote_screen.dart';
import 'package:online_remote/features/settings/settings_controller.dart';
import 'package:online_remote/features/settings/settings_screen.dart';
import 'package:online_remote/protocols/demo/demo_driver.dart';
import 'package:online_remote/protocols/discovery/lan_discovery_service.dart';
import 'package:online_remote/protocols/discovery/wake_on_lan.dart';
import 'package:online_remote/protocols/registry/protocol_registry.dart';

/// Root MaterialApp kết nối các feature module thông qua typed routes.
class OnlineRemoteApp extends StatelessWidget {
  const OnlineRemoteApp({
    super.key,
    required this.storage,
    required this.haptics,
    required this.wifiInfo,
    required this.demoDriver,
    required this.registry,
    required this.discovery,
    required this.wol,
  });

  final AppStorage storage;
  final HapticService haptics;
  final WifiInfoService wifiInfo;
  final DemoDriver demoDriver;
  final ProtocolRegistry registry;
  final LanDiscoveryService discovery;
  final WakeOnLanService wol;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Online Remote',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.dark(),
      initialRoute: AppRoutes.home,
      onGenerateRoute: (settings) {
        switch (settings.name) {
          case AppRoutes.home:
            return MaterialPageRoute<void>(
              builder: (ctx) => HomeMenuScreen(
                storage: storage,
                wifiInfo: wifiInfo,
                onOpenConnect: () =>
                    Navigator.of(ctx).pushNamed(AppRoutes.connect),
                onOpenRemote: (id) => Navigator.of(ctx).pushNamed(
                  AppRoutes.remote,
                  arguments: RemoteRouteArgs(deviceId: id),
                ),
                onOpenSettings: () =>
                    Navigator.of(ctx).pushNamed(AppRoutes.settings),
              ),
            );
          case AppRoutes.connect:
            return MaterialPageRoute<void>(
              builder: (ctx) {
                final controller = DeviceListController(
                  storage: storage,
                  registry: registry,
                  demoDriver: demoDriver,
                  discovery: discovery,
                  wol: wol,
                  wifiInfo: wifiInfo,
                );
                return ConnectScreen(
                  controller: controller,
                  onOpenRemote: (device) => Navigator.of(ctx).pushNamed(
                    AppRoutes.remote,
                    arguments: RemoteRouteArgs(deviceId: device.id),
                  ),
                );
              },
            );
          case AppRoutes.remote:
            final args = settings.arguments as RemoteRouteArgs;
            return MaterialPageRoute<void>(
              builder: (_) => RemoteScreen(
                controller: RemoteController(
                  deviceId: args.deviceId,
                  storage: storage,
                  registry: registry,
                  haptics: haptics,
                  wol: wol,
                  demoDriver: demoDriver,
                ),
              ),
            );
          case AppRoutes.settings:
            return MaterialPageRoute<void>(
              builder: (_) => SettingsScreen(
                controller: SettingsController(
                  storage: storage,
                  haptics: haptics,
                  wifiInfo: wifiInfo,
                ),
              ),
            );
          default:
            return null;
        }
      },
    );
  }
}
