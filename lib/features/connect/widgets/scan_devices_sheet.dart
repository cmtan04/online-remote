import 'package:flutter/material.dart';
import 'package:online_remote/app/theme.dart';
import 'package:online_remote/core/utils/network_validators.dart';
import 'package:online_remote/features/connect/device_list_controller.dart';
import 'package:online_remote/protocols/discovery/lan_discovery_service.dart';

/// Bottom sheet hiển thị kết quả quét Wi-Fi/LAN (SSDP, mDNS, PJLink).
class ScanDevicesSheet extends StatefulWidget {
  const ScanDevicesSheet({
    super.key,
    required this.controller,
  });

  final DeviceListController controller;

  @override
  State<ScanDevicesSheet> createState() => _ScanDevicesSheetState();
}

class _ScanDevicesSheetState extends State<ScanDevicesSheet> {
  @override
  void initState() {
    super.initState();
    widget.controller.scanLan();
  }

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.all(AppTokens.spaceMd),
        child: ListenableBuilder(
          listenable: widget.controller,
          builder: (context, _) {
            final ctrl = widget.controller;
            return Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        'Quét thiết bị trong Wi-Fi',
                        style: Theme.of(context).textTheme.titleLarge,
                      ),
                    ),
                    IconButton(
                      onPressed: ctrl.isScanning ? null : ctrl.scanLan,
                      icon: const Icon(Icons.refresh),
                      tooltip: 'Quét lại',
                    ),
                  ],
                ),
                const SizedBox(height: AppTokens.spaceMd),
                if (ctrl.isScanning)
                  const Padding(
                    padding: EdgeInsets.symmetric(vertical: AppTokens.spaceLg),
                    child: Column(
                      children: [
                        CircularProgressIndicator(),
                        SizedBox(height: AppTokens.spaceSm),
                        Text('Đang dò SSDP, mDNS và cổng PJLink...'),
                      ],
                    ),
                  )
                else if (ctrl.discovered.isEmpty)
                  Padding(
                    padding: const EdgeInsets.symmetric(
                      vertical: AppTokens.spaceLg,
                    ),
                    child: Text(
                      'Không tìm thấy TV hoặc máy chiếu mới trong mạng Wi-Fi hiện tại.\nBạn có thể thêm thủ công bằng IP.',
                      style: Theme.of(context).textTheme.bodyMedium,
                    ),
                  )
                else
                  ConstrainedBox(
                    constraints: const BoxConstraints(maxHeight: 320),
                    child: ListView.separated(
                      shrinkWrap: true,
                      itemCount: ctrl.discovered.length,
                      separatorBuilder: (_, _) =>
                          const SizedBox(height: AppTokens.spaceSm),
                      itemBuilder: (context, index) {
                        final DiscoveredDevice item = ctrl.discovered[index];
                        return Card(
                          child: ListTile(
                            title: Text(item.name),
                            subtitle: Text(
                              '${item.ip}:${item.port} • ${NetworkValidators.protocolDisplayName(item.protocol)}',
                            ),
                            trailing: FilledButton(
                              onPressed: () async {
                                await ctrl.addDiscoveredDevice(item);
                                if (context.mounted) Navigator.of(context).pop();
                              },
                              child: const Text('Thêm'),
                            ),
                          ),
                        );
                      },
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
