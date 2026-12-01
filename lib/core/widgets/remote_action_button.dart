import 'package:flutter/material.dart';
import 'package:online_remote/app/theme.dart';

/// Nút bấm công thái học dùng cho cụm phím Remote thống nhất.
class RemoteActionButton extends StatelessWidget {
  const RemoteActionButton({
    super.key,
    required this.icon,
    required this.label,
    this.onPressed,
    this.isActive = false,
    this.isDestructive = false,
    this.showLabel = false,
  });

  final IconData icon;
  final String label;
  final VoidCallback? onPressed;
  final bool isActive;
  final bool isDestructive;
  final bool showLabel;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final background = isDestructive
        ? colorScheme.errorContainer
        : isActive
            ? colorScheme.primaryContainer
            : colorScheme.surfaceContainerHighest;
    final foreground = isDestructive
        ? colorScheme.onErrorContainer
        : isActive
            ? colorScheme.onPrimaryContainer
            : colorScheme.onSurface;
    final effectiveFg =
        onPressed == null ? foreground.withValues(alpha: 0.35) : foreground;

    return Semantics(
      button: true,
      enabled: onPressed != null,
      label: label,
      child: Material(
        color: background,
        borderRadius: BorderRadius.circular(AppTokens.radiusMd),
        child: InkWell(
          onTap: onPressed,
          borderRadius: BorderRadius.circular(AppTokens.radiusMd),
          child: Padding(
            padding: const EdgeInsets.symmetric(
              horizontal: AppTokens.spaceMd,
              vertical: AppTokens.spaceSm + 4,
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(icon, color: effectiveFg, size: 22),
                if (showLabel) ...[
                  const SizedBox(height: AppTokens.spaceXs),
                  Text(
                    label,
                    style: Theme.of(context).textTheme.labelSmall?.copyWith(
                          color: effectiveFg,
                        ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}
