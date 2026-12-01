import 'package:flutter/material.dart';
import 'package:online_remote/app/theme.dart';
import 'package:online_remote/core/models/remote_device.dart';

/// Hiển thị nhãn trạng thái khả dụng của thiết bị theo thời gian thực.
class StatusBadge extends StatelessWidget {
  const StatusBadge({
    super.key,
    required this.availability,
  });

  final DeviceAvailability availability;

  @override
  Widget build(BuildContext context) {
    final (color, label) = switch (availability) {
      DeviceAvailability.controllable => (
          AppTokens.statusReady,
          'Có thể điều khiển',
        ),
      DeviceAvailability.pairingRequired => (
          AppTokens.statusWarning,
          'Cần ghép đôi',
        ),
      DeviceAvailability.unreachable => (
          AppTokens.statusOffline,
          'Chưa thể điều khiển',
        ),
      DeviceAvailability.checking => (
          AppTokens.statusChecking,
          'Đang kiểm tra',
        ),
    };

    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: AppTokens.spaceSm + 2,
        vertical: AppTokens.spaceXs,
      ),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(AppTokens.radiusPill),
        border: Border.all(color: color.withValues(alpha: 0.45)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 8,
            height: 8,
            decoration: BoxDecoration(color: color, shape: BoxShape.circle),
          ),
          const SizedBox(width: 6),
          Text(
            label,
            style: Theme.of(context).textTheme.labelSmall?.copyWith(
                  color: color,
                  fontWeight: FontWeight.w600,
                ),
          ),
        ],
      ),
    );
  }
}
