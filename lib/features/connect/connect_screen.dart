import 'package:flutter/material.dart';
import 'package:online_remote/app/theme.dart';
import 'package:online_remote/core/models/remote_device.dart';
import 'package:online_remote/core/utils/network_validators.dart';
import 'package:online_remote/core/widgets/status_badge.dart';
import 'package:online_remote/features/connect/device_list_controller.dart';
import 'package:online_remote/features/connect/widgets/manual_ip_sheet.dart';
import 'package:online_remote/features/connect/widgets/scan_devices_sheet.dart';
import 'package:online_remote/protocols/demo/demo_driver.dart';

/// Màn hình Kết nối: hiển thị danh sách thiết bị đã lưu kèm trạng thái sẵn sàng điều khiển.
class ConnectScreen extends StatefulWidget {
  const ConnectScreen({
    super.key,
    required this.controller,
    required this.onOpenRemote,
  });

  final DeviceListController controller;
  final ValueChanged<RemoteDevice> onOpenRemote;

  @override
  State<ConnectScreen> createState() => _ConnectScreenState();
}

class _ConnectScreenState extends State<ConnectScreen> {
  @override
  void initState() {
    super.initState();
    widget.controller.loadAndProbeDevices();
  }

  Future<void> _openManualIpSheet() async {
    final input = await showModalBottomSheet<ManualDeviceInput>(
      context: context,
      isScrollControlled: true,
      builder: (_) => const ManualIpSheet(),
    );
    if (input == null || !mounted) return;
    try {
      await widget.controller.addManualDevice(
        name: input.name,
        ip: input.ip,
        port: input.port,
        deviceType: input.deviceType,
        protocol: input.protocol,
        macAddress: input.macAddress,
      );
    } on ArgumentError catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(e.message.toString())),
      );
    }
  }

  Future<void> _openScanSheet() async {
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (_) => ScanDevicesSheet(controller: widget.controller),
    );
  }

  Future<void> _handleDeviceTap(DeviceWithStatus item) async {
    final device = item.device;
    if (item.availability == DeviceAvailability.controllable) {
      widget.onOpenRemote(device);
      return;
    }

    if (item.availability == DeviceAvailability.pairingRequired) {
      String? pin;
      if (device.protocol == ProtocolType.androidTv ||
          device.protocol == ProtocolType.pjlink) {
        pin = await _askPinOrPassword(device);
        if (pin == null) return;
      }
      try {
        final paired = await widget.controller.pairDevice(device, pin: pin);
        if (mounted) widget.onOpenRemote(paired);
      } catch (e) {
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Ghép đôi thất bại: $e')),
        );
      }
      return;
    }

    // Chưa thể điều khiển -> hiển thị tùy chọn Wake-on-LAN hoặc thử kết nối lại
    if (!mounted) return;
    await showModalBottomSheet<void>(
      context: context,
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(AppTokens.spaceMd),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                '${device.name} chưa thể điều khiển',
                style: Theme.of(context).textTheme.titleMedium,
              ),
              const SizedBox(height: AppTokens.spaceSm),
              const Text(
                'Thiết bị đang tắt nguồn, đang ngủ hoặc điện thoại không ở trong cùng mạng Wi-Fi.',
              ),
              const SizedBox(height: AppTokens.spaceMd),
              if (device.capabilities.supportsWakeOnLan &&
                  device.macAddress != null)
                FilledButton.icon(
                  onPressed: () async {
                    Navigator.of(ctx).pop();
                    await widget.controller.sendWakeOnLan(device);
                    if (mounted) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(
                          content: Text('Đã gửi gói Wake-on-LAN tới thiết bị.'),
                        ),
                      );
                    }
                  },
                  icon: const Icon(Icons.power_settings_new),
                  label: const Text('Gửi Wake-on-LAN đánh thức'),
                ),
              const SizedBox(height: AppTokens.spaceSm),
              OutlinedButton.icon(
                onPressed: () {
                  Navigator.of(ctx).pop();
                  widget.controller.loadAndProbeDevices();
                },
                icon: const Icon(Icons.refresh),
                label: const Text('Kiểm tra lại trạng thái'),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<String?> _askPinOrPassword(RemoteDevice device) async {
    final pinCtrl = TextEditingController();
    final isAndroidTv = device.protocol == ProtocolType.androidTv;
    final res = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(
          isAndroidTv ? 'Nhập mã PIN trên TV/Máy chiếu' : 'Nhập mật khẩu PJLink',
        ),
        content: TextField(
          controller: pinCtrl,
          autofocus: true,
          decoration: InputDecoration(
            hintText: isAndroidTv ? 'Mã HEX 6 ký tự (vd: A1B2C3)' : 'Mật khẩu',
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('Hủy'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(ctx).pop(pinCtrl.text.trim()),
            child: const Text('Xác nhận'),
          ),
        ],
      ),
    );
    pinCtrl.dispose();
    return res;
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Kết nối thiết bị'),
        actions: [
          IconButton(
            onPressed: _openScanSheet,
            icon: const Icon(Icons.radar),
            tooltip: 'Quét Wi-Fi',
          ),
          IconButton(
            onPressed: _openManualIpSheet,
            icon: const Icon(Icons.add),
            tooltip: 'Thêm bằng IP',
          ),
        ],
      ),
      body: SafeArea(
        child: ListenableBuilder(
          listenable: widget.controller,
          builder: (context, _) {
            final ctrl = widget.controller;
            return RefreshIndicator(
              onRefresh: ctrl.loadAndProbeDevices,
              child: ctrl.devices.isEmpty
                  ? ListView(
                      padding: const EdgeInsets.all(AppTokens.spaceLg),
                      children: [
                        const SizedBox(height: AppTokens.spaceXl),
                        const Icon(Icons.tv_off, size: 56),
                        const SizedBox(height: AppTokens.spaceMd),
                        Text(
                          'Chưa có thiết bị nào được lưu',
                          textAlign: TextAlign.center,
                          style: Theme.of(context).textTheme.titleMedium,
                        ),
                        const SizedBox(height: AppTokens.spaceSm),
                        const Text(
                          'Hãy quét mạng Wi-Fi hoặc thêm địa chỉ IP của TV / máy chiếu.',
                          textAlign: TextAlign.center,
                        ),
                        const SizedBox(height: AppTokens.spaceLg),
                        FilledButton.icon(
                          onPressed: _openScanSheet,
                          icon: const Icon(Icons.wifi_find),
                          label: const Text('Quét Wi-Fi'),
                        ),
                        const SizedBox(height: AppTokens.spaceSm),
                        OutlinedButton.icon(
                          onPressed: _openManualIpSheet,
                          icon: const Icon(Icons.edit_location_alt_outlined),
                          label: const Text('Thêm thủ công bằng IP'),
                        ),
                      ],
                    )
                  : ListView.separated(
                      padding: const EdgeInsets.all(AppTokens.spaceMd),
                      itemCount: ctrl.devices.length,
                      separatorBuilder: (_, _) =>
                          const SizedBox(height: AppTokens.spaceSm + 2),
                      itemBuilder: (context, index) {
                        final item = ctrl.devices[index];
                        final device = item.device;
                        final isDemoProj =
                            device.id == DemoDriver.demoProjectorId;

                        return Card(
                          child: InkWell(
                            onTap: () => _handleDeviceTap(item),
                            borderRadius:
                                BorderRadius.circular(AppTokens.radiusMd),
                            child: Padding(
                              padding: const EdgeInsets.all(AppTokens.spaceMd),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    children: [
                                      Icon(
                                        device.deviceType ==
                                                DeviceType.projector
                                            ? Icons.videocam_outlined
                                            : Icons.tv,
                                        size: 28,
                                      ),
                                      const SizedBox(
                                        width: AppTokens.spaceSm + 4,
                                      ),
                                      Expanded(
                                        child: Column(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          children: [
                                            Text(
                                              device.name,
                                              style: Theme.of(context)
                                                  .textTheme
                                                  .titleMedium
                                                  ?.copyWith(
                                                    fontWeight: FontWeight.w600,
                                                  ),
                                            ),
                                            const SizedBox(height: 2),
                                            Text(
                                              '${device.ip} • ${NetworkValidators.protocolDisplayName(device.protocol)}',
                                              style: Theme.of(context)
                                                  .textTheme
                                                  .bodySmall,
                                            ),
                                          ],
                                        ),
                                      ),
                                      if (!device.isDemo)
                                        IconButton(
                                          icon: const Icon(
                                            Icons.delete_outline,
                                          ),
                                          tooltip: 'Xóa',
                                          onPressed: () =>
                                              ctrl.deleteDevice(device.id),
                                        ),
                                    ],
                                  ),
                                  const SizedBox(height: AppTokens.spaceSm + 4),
                                  Row(
                                    mainAxisAlignment:
                                        MainAxisAlignment.spaceBetween,
                                    children: [
                                      StatusBadge(
                                        availability: item.availability,
                                      ),
                                      if (isDemoProj)
                                        Row(
                                          mainAxisSize: MainAxisSize.min,
                                          children: [
                                            Text(
                                              'Giả lập mạng',
                                              style: Theme.of(context)
                                                  .textTheme
                                                  .labelSmall,
                                            ),
                                            Switch(
                                              key: const Key(
                                                'demo-projector-online-switch',
                                              ),
                                              value: ctrl.isDemoProjectorOnline,
                                              onChanged: ctrl
                                                  .toggleDemoProjectorOnline,
                                            ),
                                          ],
                                        ),
                                    ],
                                  ),
                                ],
                              ),
                            ),
                          ),
                        );
                      },
                    ),
            );
          },
        ),
      ),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(
            AppTokens.spaceMd,
            AppTokens.spaceXs,
            AppTokens.spaceMd,
            AppTokens.spaceMd,
          ),
          child: Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: _openScanSheet,
                  icon: const Icon(Icons.wifi_find),
                  label: const Text('Quét Wi-Fi'),
                ),
              ),
              const SizedBox(width: AppTokens.spaceSm + 4),
              Expanded(
                child: FilledButton.icon(
                  onPressed: _openManualIpSheet,
                  icon: const Icon(Icons.add),
                  label: const Text('Thêm bằng IP'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
