import 'package:flutter/material.dart';
import 'package:online_remote/app/theme.dart';
import 'package:online_remote/core/network/wifi_info_service.dart';
import 'package:online_remote/core/storage/app_storage.dart';
import 'package:online_remote/protocols/demo/demo_driver.dart';

/// Màn hình Menu chính gồm đúng 3 mục: Kết nối, Điều khiển gần nhất, Cài đặt.
class HomeMenuScreen extends StatefulWidget {
  const HomeMenuScreen({
    super.key,
    required this.storage,
    required this.wifiInfo,
    required this.onOpenConnect,
    required this.onOpenRemote,
    required this.onOpenSettings,
  });

  final AppStorage storage;
  final WifiInfoService wifiInfo;
  final VoidCallback onOpenConnect;
  final ValueChanged<String> onOpenRemote;
  final VoidCallback onOpenSettings;

  @override
  State<HomeMenuScreen> createState() => _HomeMenuScreenState();
}

class _HomeMenuScreenState extends State<HomeMenuScreen> {
  NetworkStatusInfo? _networkStatus;

  @override
  void initState() {
    super.initState();
    _loadNetwork();
  }

  Future<void> _loadNetwork() async {
    final status = await widget.wifiInfo.readStatus();
    if (!mounted) return;
    setState(() {
      _networkStatus = status;
    });
  }

  void _handleOpenRecent() {
    final settings = widget.storage.loadSettings();
    final lastId = settings.lastDeviceId;
    final availableIds = <String>{
      ...widget.storage.loadDevices().map((d) => d.id),
      if (settings.demoModeEnabled) ...DemoDriver.seedDevices().map((d) => d.id),
    };

    if (lastId == null || !availableIds.contains(lastId)) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: const Text(
            'Chưa có thiết bị gần nhất khả dụng. Hãy chọn từ mục Kết nối.',
          ),
          action: SnackBarAction(
            label: 'Kết nối',
            onPressed: widget.onOpenConnect,
          ),
        ),
      );
      return;
    }

    widget.onOpenRemote(lastId);
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final net = _networkStatus;
    final wifiLabel = net == null
        ? 'Đang kiểm tra mạng Wi-Fi...'
        : net.isOnPrivateLan
            ? 'Wi-Fi LAN: ${net.wifiName ?? "Nội bộ"} (${net.localIp})'
            : 'Chưa kết nối mạng Wi-Fi nội bộ';

    return Scaffold(
      appBar: AppBar(
        title: const Text('Online Remote'),
        actions: [
          IconButton(
            onPressed: _loadNetwork,
            icon: const Icon(Icons.refresh),
            tooltip: 'Làm mới trạng thái mạng',
          ),
        ],
      ),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(AppTokens.spaceMd),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Container(
                padding: const EdgeInsets.all(AppTokens.spaceMd),
                decoration: BoxDecoration(
                  color: colorScheme.surfaceContainerHigh,
                  borderRadius: BorderRadius.circular(AppTokens.radiusMd),
                ),
                child: Row(
                  children: [
                    Icon(
                      net?.isOnPrivateLan == true
                          ? Icons.wifi
                          : Icons.wifi_off_outlined,
                      color: net?.isOnPrivateLan == true
                          ? AppTokens.statusReady
                          : AppTokens.statusWarning,
                    ),
                    const SizedBox(width: AppTokens.spaceSm + 4),
                    Expanded(
                      child: Text(
                        wifiLabel,
                        style: Theme.of(context).textTheme.bodyMedium,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: AppTokens.spaceLg),
              _MenuActionCard(
                icon: Icons.cast_connected,
                title: 'Kết nối',
                subtitle: 'Xem danh sách TV/máy chiếu đã lưu, trạng thái sẵn sàng & quét Wi-Fi',
                isPrimary: true,
                onTap: widget.onOpenConnect,
              ),
              const SizedBox(height: AppTokens.spaceMd),
              _MenuActionCard(
                icon: Icons.settings_remote,
                title: 'Điều khiển gần nhất',
                subtitle: 'Mở nhanh bảng điều khiển của thiết bị vừa dùng trước đó',
                onTap: _handleOpenRecent,
              ),
              const SizedBox(height: AppTokens.spaceMd),
              _MenuActionCard(
                icon: Icons.tune,
                title: 'Cài đặt',
                subtitle: 'Đổi tên/xóa thiết bị, bật/tắt rung, chế độ Demo & thông tin Wi-Fi',
                onTap: widget.onOpenSettings,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _MenuActionCard extends StatelessWidget {
  const _MenuActionCard({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onTap,
    this.isPrimary = false,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback onTap;
  final bool isPrimary;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final bg = isPrimary
        ? colorScheme.primaryContainer
        : colorScheme.surfaceContainerHigh;
    final fg = isPrimary ? colorScheme.onPrimaryContainer : colorScheme.onSurface;

    return Material(
      color: bg,
      borderRadius: BorderRadius.circular(AppTokens.radiusLg),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(AppTokens.radiusLg),
        child: Padding(
          padding: const EdgeInsets.all(AppTokens.spaceLg),
          child: Row(
            children: [
              Icon(icon, size: 32, color: fg),
              const SizedBox(width: AppTokens.spaceMd),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: Theme.of(context).textTheme.titleMedium?.copyWith(
                            color: fg,
                            fontWeight: FontWeight.w700,
                          ),
                    ),
                    const SizedBox(height: AppTokens.spaceXs),
                    Text(
                      subtitle,
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                            color: fg.withValues(alpha: 0.8),
                          ),
                    ),
                  ],
                ),
              ),
              Icon(Icons.chevron_right, color: fg.withValues(alpha: 0.7)),
            ],
          ),
        ),
      ),
    );
  }
}
