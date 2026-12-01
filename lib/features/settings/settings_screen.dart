import 'package:flutter/material.dart';
import 'package:online_remote/app/theme.dart';
import 'package:online_remote/core/utils/network_validators.dart';
import 'package:online_remote/features/settings/settings_controller.dart';

/// Màn hình Cài đặt: bật/tắt rung, Demo Mode, quản lý thiết bị & thông tin Wi-Fi.
class SettingsScreen extends StatefulWidget {
  const SettingsScreen({
    super.key,
    required this.controller,
  });

  final SettingsController controller;

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  @override
  void initState() {
    super.initState();
    widget.controller.load();
  }

  Future<void> _showRenameDialog(String id, String currentName) async {
    final textController = TextEditingController(text: currentName);
    final updated = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Đổi tên thiết bị'),
        content: TextField(
          controller: textController,
          autofocus: true,
          decoration: const InputDecoration(hintText: 'Nhập tên mới'),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('Hủy'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(ctx).pop(textController.text),
            child: const Text('Lưu'),
          ),
        ],
      ),
    );
    textController.dispose();
    if (updated != null && updated.trim().isNotEmpty) {
      await widget.controller.renameDevice(id, updated);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Cài đặt')),
      body: SafeArea(
        child: ListenableBuilder(
          listenable: widget.controller,
          builder: (context, _) {
            final ctrl = widget.controller;
            if (ctrl.isLoading) {
              return const Center(child: CircularProgressIndicator());
            }
            final net = ctrl.networkStatus;
            return ListView(
              padding: const EdgeInsets.all(AppTokens.spaceMd),
              children: [
                Card(
                  child: Column(
                    children: [
                      SwitchListTile(
                        title: const Text('Rung phản hồi khi bấm nút'),
                        subtitle: const Text('Tạo phản hồi xúc giác nhẹ khi điều khiển'),
                        value: ctrl.settings.hapticEnabled,
                        onChanged: ctrl.toggleHaptic,
                      ),
                      const Divider(height: 1),
                      SwitchListTile(
                        title: const Text('Chế độ Demo (TV & Máy chiếu giả lập)'),
                        subtitle: const Text('Trải nghiệm đầy đủ khi chưa có thiết bị thật'),
                        value: ctrl.settings.demoModeEnabled,
                        onChanged: ctrl.toggleDemoMode,
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: AppTokens.spaceMd),
                Card(
                  child: ListTile(
                    leading: const Icon(Icons.wifi),
                    title: Text('Wi-Fi: ${net?.wifiName ?? "Không xác định"}'),
                    subtitle: Text(
                      'IP nội bộ: ${net?.localIp ?? "Chưa kết nối LAN"}',
                    ),
                  ),
                ),
                const SizedBox(height: AppTokens.spaceLg),
                Text(
                  'Thiết bị đã lưu (${ctrl.savedDevices.length})',
                  style: Theme.of(context).textTheme.titleSmall,
                ),
                const SizedBox(height: AppTokens.spaceSm),
                if (ctrl.savedDevices.isEmpty)
                  const Card(
                    child: Padding(
                      padding: EdgeInsets.all(AppTokens.spaceMd),
                      child: Text('Chưa lưu thiết bị vật lý nào.'),
                    ),
                  )
                else
                  ...ctrl.savedDevices.map(
                    (device) => Padding(
                      padding: const EdgeInsets.only(bottom: AppTokens.spaceSm),
                      child: Card(
                        child: ListTile(
                          title: Text(device.name),
                          subtitle: Text(
                            '${device.ip}:${device.port} • ${NetworkValidators.protocolDisplayName(device.protocol)}',
                          ),
                          trailing: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              IconButton(
                                icon: const Icon(Icons.edit_outlined),
                                tooltip: 'Đổi tên',
                                onPressed: () =>
                                    _showRenameDialog(device.id, device.name),
                              ),
                              IconButton(
                                icon: const Icon(Icons.delete_outline),
                                tooltip: 'Xóa thiết bị',
                                onPressed: () => ctrl.deleteDevice(device.id),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
              ],
            );
          },
        ),
      ),
    );
  }
}
