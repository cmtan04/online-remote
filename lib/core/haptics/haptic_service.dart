import 'package:flutter/services.dart';

/// Điều khiển rung phản hồi khi người dùng bấm nút remote.
class HapticService {
  HapticService({this.enabled = true});

  bool enabled;

  Future<void> lightTap() async {
    if (!enabled) return;
    try {
      await HapticFeedback.lightImpact();
    } catch (_) {
      // Bỏ qua trên nền tảng không hỗ trợ rung (desktop/test VM).
    }
  }

  Future<void> selectionClick() async {
    if (!enabled) return;
    try {
      await HapticFeedback.selectionClick();
    } catch (_) {
      // Bỏ qua trên nền tảng không hỗ trợ rung.
    }
  }
}
