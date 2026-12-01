import 'package:flutter/material.dart';
import 'package:online_remote/app/theme.dart';
import 'package:online_remote/core/models/remote_device.dart';

/// Vùng Touchpad điều khiển chuột ảo thực (LG webOS) hoặc vuốt cử chỉ (Android TV / Samsung / Roku).
class VirtualTouchpad extends StatefulWidget {
  const VirtualTouchpad({
    super.key,
    required this.mode,
    required this.onPointerMove,
    required this.onTap,
    required this.onGestureSwipe,
  });

  final TouchpadMode mode;
  final void Function(double dx, double dy) onPointerMove;
  final VoidCallback onTap;
  final ValueChanged<Offset> onGestureSwipe;

  @override
  State<VirtualTouchpad> createState() => _VirtualTouchpadState();
}

class _VirtualTouchpadState extends State<VirtualTouchpad> {
  Offset _swipeDelta = Offset.zero;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final isNative = widget.mode == TouchpadMode.nativePointer;
    final title = isNative
        ? 'Chuột ảo (Rê để di chuyển • Chạm để Click)'
        : 'Touchpad cử chỉ (Vuốt để điều hướng • Chạm để OK)';

    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: widget.onTap,
      onPanStart: (_) => _swipeDelta = Offset.zero,
      onPanUpdate: (details) {
        if (isNative) {
          widget.onPointerMove(details.delta.dx, details.delta.dy);
        } else {
          _swipeDelta += details.delta;
        }
      },
      onPanEnd: (_) {
        if (!isNative && _swipeDelta != Offset.zero) {
          widget.onGestureSwipe(_swipeDelta);
          _swipeDelta = Offset.zero;
        }
      },
      child: Container(
        height: 176,
        width: double.infinity,
        decoration: BoxDecoration(
          color: colorScheme.surfaceContainerHigh,
          borderRadius: BorderRadius.circular(AppTokens.radiusLg),
          border: Border.all(
            color: colorScheme.primary.withValues(alpha: 0.35),
          ),
        ),
        child: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                isNative ? Icons.mouse_outlined : Icons.swipe_outlined,
                size: 32,
                color: colorScheme.primary,
              ),
              const SizedBox(height: AppTokens.spaceSm),
              Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: AppTokens.spaceMd,
                ),
                child: Text(
                  title,
                  textAlign: TextAlign.center,
                  style: Theme.of(context).textTheme.bodySmall,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
