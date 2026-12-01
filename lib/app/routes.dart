/// Các tên route cố định của Online Remote.
abstract final class AppRoutes {
  static const String home = '/';
  static const String connect = '/connect';
  static const String remote = '/remote';
  static const String settings = '/settings';
}

/// Tham số có định kiểu khi điều hướng sang màn hình Remote thống nhất.
class RemoteRouteArgs {
  const RemoteRouteArgs({
    required this.deviceId,
  });

  final String deviceId;
}
