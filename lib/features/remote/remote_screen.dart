import 'package:flutter/material.dart';
import 'package:online_remote/app/theme.dart';
import 'package:online_remote/core/models/remote_device.dart';
import 'package:online_remote/core/utils/network_validators.dart';
import 'package:online_remote/core/widgets/remote_action_button.dart';
import 'package:online_remote/features/remote/remote_controller.dart';
import 'package:online_remote/features/remote/widgets/dpad_cluster.dart';
import 'package:online_remote/features/remote/widgets/keyboard_sheet.dart';
import 'package:online_remote/features/remote/widgets/virtual_touchpad.dart';

/// Màn hình Remote thống nhất cho cả TV và Máy chiếu, bật nút theo RemoteCapabilities.
class RemoteScreen extends StatefulWidget {
  const RemoteScreen({
    super.key,
    required this.controller,
  });

  final RemoteController controller;

  @override
  State<RemoteScreen> createState() => _RemoteScreenState();
}

class _RemoteScreenState extends State<RemoteScreen> {
  @override
  void initState() {
    super.initState();
    widget.controller.initialize();
  }

  @override
  void dispose() {
    widget.controller.dispose();
    super.dispose();
  }

  Future<void> _openKeyboard() async {
    final text = await showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      builder: (_) => const KeyboardSheet(),
    );
    if (text != null && text.isNotEmpty) {
      await widget.controller.sendText(text);
    }
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: widget.controller,
      builder: (context, _) {
        final ctrl = widget.controller;
        final device = ctrl.device;
        final caps = ctrl.capabilities;

        return Scaffold(
          appBar: AppBar(
            title: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(device?.name ?? 'Điều khiển'),
                if (device != null)
                  Text(
                    '${device.ip} • ${NetworkValidators.protocolDisplayName(device.protocol)}',
                    style: Theme.of(context).textTheme.labelSmall,
                  ),
              ],
            ),
          ),
          body: SafeArea(
            child: ctrl.isConnecting
                ? const Center(child: CircularProgressIndicator())
                : SingleChildScrollView(
                    padding: const EdgeInsets.all(AppTokens.spaceMd),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        if (ctrl.errorMessage != null)
                          Card(
                            color: Theme.of(context).colorScheme.errorContainer,
                            child: Padding(
                              padding: const EdgeInsets.all(AppTokens.spaceMd),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    ctrl.errorMessage!,
                                    style: TextStyle(
                                      color: Theme.of(context)
                                          .colorScheme
                                          .onErrorContainer,
                                    ),
                                  ),
                                  const SizedBox(height: AppTokens.spaceSm),
                                  Wrap(
                                    spacing: AppTokens.spaceSm,
                                    children: [
                                      OutlinedButton(
                                        onPressed: ctrl.initialize,
                                        child: const Text('Thử lại'),
                                      ),
                                      if (ctrl.canOfferWol)
                                        FilledButton(
                                          onPressed: ctrl.wakeDevice,
                                          child: const Text('Đánh thức (WoL)'),
                                        ),
                                    ],
                                  ),
                                ],
                              ),
                            ),
                          ),
                        const SizedBox(height: AppTokens.spaceSm),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                          children: [
                            RemoteActionButton(
                              icon: Icons.power_settings_new,
                              label: 'Power',
                              showLabel: true,
                              isDestructive: true,
                              onPressed: caps.hasPower
                                  ? () => ctrl.sendCommand(
                                        RemoteCommand.powerToggle,
                                      )
                                  : null,
                            ),
                            RemoteActionButton(
                              icon: Icons.input,
                              label: 'Source',
                              showLabel: true,
                              onPressed: caps.hasInputSource
                                  ? () => ctrl.sendCommand(
                                        RemoteCommand.sourceInput,
                                      )
                                  : null,
                            ),
                            RemoteActionButton(
                              icon: Icons.keyboard,
                              label: 'Bàn phím',
                              showLabel: true,
                              onPressed:
                                  caps.hasKeyboard ? _openKeyboard : null,
                            ),
                          ],
                        ),
                        const SizedBox(height: AppTokens.spaceLg),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                          children: [
                            RemoteActionButton(
                              icon: Icons.volume_down,
                              label: 'Giảm âm',
                              showLabel: true,
                              onPressed: caps.hasVolume
                                  ? () => ctrl.sendCommand(
                                        RemoteCommand.volumeDown,
                                      )
                                  : null,
                            ),
                            RemoteActionButton(
                              icon: Icons.volume_off,
                              label: 'Mute',
                              showLabel: true,
                              onPressed: caps.hasVolume
                                  ? () => ctrl.sendCommand(RemoteCommand.mute)
                                  : null,
                            ),
                            RemoteActionButton(
                              icon: Icons.volume_up,
                              label: 'Tăng âm',
                              showLabel: true,
                              onPressed: caps.hasVolume
                                  ? () => ctrl.sendCommand(
                                        RemoteCommand.volumeUp,
                                      )
                                  : null,
                            ),
                          ],
                        ),
                        const SizedBox(height: AppTokens.spaceLg),
                        Center(
                          child: DpadCluster(
                            enabled: caps.hasDpad,
                            onCommand: ctrl.sendCommand,
                          ),
                        ),
                        const SizedBox(height: AppTokens.spaceMd),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                          children: [
                            RemoteActionButton(
                              icon: Icons.arrow_back,
                              label: 'Back',
                              showLabel: true,
                              onPressed: caps.hasDpad
                                  ? () => ctrl.sendCommand(RemoteCommand.back)
                                  : null,
                            ),
                            RemoteActionButton(
                              icon: Icons.home_outlined,
                              label: 'Home',
                              showLabel: true,
                              onPressed: caps.hasDpad
                                  ? () => ctrl.sendCommand(RemoteCommand.home)
                                  : null,
                            ),
                          ],
                        ),
                        if (caps.touchpadMode != TouchpadMode.none) ...[
                          const SizedBox(height: AppTokens.spaceLg),
                          VirtualTouchpad(
                            mode: caps.touchpadMode,
                            onPointerMove: ctrl.onPointerMove,
                            onTap: () => caps.touchpadMode ==
                                    TouchpadMode.nativePointer
                                ? ctrl.onPointerTap()
                                : ctrl.sendCommand(RemoteCommand.dpadOk),
                            onGestureSwipe: ctrl.onGestureSwipe,
                          ),
                        ],
                        if (ctrl.demoLogs != null) ...[
                          const SizedBox(height: AppTokens.spaceLg),
                          ValueListenableBuilder(
                            valueListenable: ctrl.demoLogs!,
                            builder: (context, logs, _) {
                              final latest = logs.take(4).toList();
                              return Card(
                                child: Padding(
                                  padding: const EdgeInsets.all(
                                    AppTokens.spaceMd,
                                  ),
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        'Nhật ký lệnh Demo',
                                        style: Theme.of(context)
                                            .textTheme
                                            .titleSmall,
                                      ),
                                      const SizedBox(
                                        height: AppTokens.spaceXs,
                                      ),
                                      if (latest.isEmpty)
                                        const Text(
                                          'Hãy bấm nút hoặc rê Touchpad để xem lệnh.',
                                        )
                                      else
                                        ...latest.map(
                                          (e) => Text(
                                            '• ${e.action}: ${e.detail ?? ""}',
                                            style: Theme.of(context)
                                                .textTheme
                                                .bodySmall,
                                          ),
                                        ),
                                    ],
                                  ),
                                ),
                              );
                            },
                          ),
                        ],
                      ],
                    ),
                  ),
          ),
        );
      },
    );
  }
}
