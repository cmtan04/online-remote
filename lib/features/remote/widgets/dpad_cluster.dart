import 'package:flutter/material.dart';
import 'package:online_remote/app/theme.dart';
import 'package:online_remote/core/models/remote_device.dart';
import 'package:online_remote/core/widgets/remote_action_button.dart';

/// Cụm D-Pad 4 hướng + OK dùng trên màn hình Remote thống nhất.
class DpadCluster extends StatelessWidget {
  const DpadCluster({
    super.key,
    required this.enabled,
    required this.onCommand,
  });

  final bool enabled;
  final ValueChanged<RemoteCommand> onCommand;

  @override
  Widget build(BuildContext context) {
    final cb = enabled ? onCommand : null;
    final colorScheme = Theme.of(context).colorScheme;

    return Container(
      padding: const EdgeInsets.all(AppTokens.spaceMd),
      decoration: BoxDecoration(
        color: colorScheme.surfaceContainerHigh,
        borderRadius: BorderRadius.circular(AppTokens.radiusLg),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          RemoteActionButton(
            icon: Icons.keyboard_arrow_up,
            label: 'Lên',
            onPressed: cb == null ? null : () => cb(RemoteCommand.dpadUp),
          ),
          const SizedBox(height: AppTokens.spaceSm),
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              RemoteActionButton(
                icon: Icons.keyboard_arrow_left,
                label: 'Trái',
                onPressed: cb == null ? null : () => cb(RemoteCommand.dpadLeft),
              ),
              const SizedBox(width: AppTokens.spaceMd),
              Semantics(
                button: true,
                enabled: enabled,
                label: 'OK',
                child: FilledButton(
                  onPressed:
                      cb == null ? null : () => cb(RemoteCommand.dpadOk),
                  style: FilledButton.styleFrom(
                    minimumSize: const Size(68, 68),
                    shape: const CircleBorder(),
                  ),
                  child: const Text(
                    'OK',
                    style: TextStyle(fontWeight: FontWeight.w700),
                  ),
                ),
              ),
              const SizedBox(width: AppTokens.spaceMd),
              RemoteActionButton(
                icon: Icons.keyboard_arrow_right,
                label: 'Phải',
                onPressed:
                    cb == null ? null : () => cb(RemoteCommand.dpadRight),
              ),
            ],
          ),
          const SizedBox(height: AppTokens.spaceSm),
          RemoteActionButton(
            icon: Icons.keyboard_arrow_down,
            label: 'Xuống',
            onPressed: cb == null ? null : () => cb(RemoteCommand.dpadDown),
          ),
        ],
      ),
    );
  }
}
