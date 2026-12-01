import 'package:online_remote/core/models/protocol_error.dart';
import 'package:online_remote/core/models/remote_device.dart';
import 'package:online_remote/protocols/android_tv/android_tv_driver.dart';
import 'package:online_remote/protocols/base/remote_driver.dart';
import 'package:online_remote/protocols/demo/demo_driver.dart';
import 'package:online_remote/protocols/lg_webos/lg_webos_driver.dart';
import 'package:online_remote/protocols/pjlink/pjlink_driver.dart';
import 'package:online_remote/protocols/roku/roku_driver.dart';
import 'package:online_remote/protocols/samsung_tizen/samsung_tizen_driver.dart';

/// Đăng ký và tra cứu driver theo ProtocolType.
class ProtocolRegistry {
  ProtocolRegistry({Map<ProtocolType, RemoteDriver>? drivers})
      : _drivers = Map.unmodifiable(drivers ?? const {});

  factory ProtocolRegistry.withDefaults({DemoDriver? demoDriver}) {
    final demo = demoDriver ?? DemoDriver();
    return ProtocolRegistry(
      drivers: {
        ProtocolType.lgWebOs: LgWebOsDriver(),
        ProtocolType.samsungTizen: SamsungTizenDriver(),
        ProtocolType.androidTv: AndroidTvDriver(),
        ProtocolType.roku: RokuDriver(),
        ProtocolType.pjlink: PjLinkDriver(),
        ProtocolType.demo: demo,
      },
    );
  }

  final Map<ProtocolType, RemoteDriver> _drivers;

  RemoteDriver driverFor(ProtocolType protocol) {
    final driver = _drivers[protocol];
    if (driver == null) {
      throw ProtocolError(
        code: ProtocolErrorCode.unsupportedCommand,
        message: 'Chưa hỗ trợ giao thức ${protocol.name}.',
      );
    }
    return driver;
  }

  bool supports(ProtocolType protocol) => _drivers.containsKey(protocol);
}
