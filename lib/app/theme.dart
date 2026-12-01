import 'package:flutter/material.dart';

/// Design tokens tập trung cho toàn bộ giao diện Online Remote.
abstract final class AppTokens {
  static const double spaceXs = 4;
  static const double spaceSm = 8;
  static const double spaceMd = 16;
  static const double spaceLg = 24;
  static const double spaceXl = 32;

  static const double radiusSm = 8;
  static const double radiusMd = 14;
  static const double radiusLg = 20;
  static const double radiusPill = 999;

  // Semantic colors dùng cho badge trạng thái & vùng nhấn remote
  static const Color seedColor = Color(0xFF38BDF8);
  static const Color darkSurface = Color(0xFF0F172A);
  static const Color darkSurfaceCard = Color(0xFF1E293B);
  static const Color statusReady = Color(0xFF22C55E);
  static const Color statusWarning = Color(0xFFF59E0B);
  static const Color statusOffline = Color(0xFFEF4444);
  static const Color statusChecking = Color(0xFF94A3B8);
}

/// Cấu hình Theme dark-first tối ưu cho phòng tối khi xem TV / thuyết trình.
abstract final class AppTheme {
  static ThemeData dark() {
    final baseScheme = ColorScheme.fromSeed(
      seedColor: AppTokens.seedColor,
      brightness: Brightness.dark,
    );

    final colorScheme = baseScheme.copyWith(
      surface: AppTokens.darkSurface,
      surfaceContainerHigh: AppTokens.darkSurfaceCard,
      surfaceContainerHighest: const Color(0xFF273449),
    );

    return ThemeData(
      useMaterial3: true,
      brightness: Brightness.dark,
      colorScheme: colorScheme,
      scaffoldBackgroundColor: colorScheme.surface,
      appBarTheme: AppBarTheme(
        backgroundColor: colorScheme.surface,
        foregroundColor: colorScheme.onSurface,
        elevation: 0,
        centerTitle: false,
      ),
      cardTheme: CardThemeData(
        color: colorScheme.surfaceContainerHigh,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppTokens.radiusMd),
        ),
        margin: EdgeInsets.zero,
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: colorScheme.surfaceContainerHigh,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppTokens.radiusLg),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: colorScheme.surfaceContainerHighest,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppTokens.radiusSm),
          borderSide: BorderSide.none,
        ),
      ),
    );
  }
}
