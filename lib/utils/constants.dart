import 'package:flutter/material.dart';

/// 全局设计常量
abstract class AppColors {
  AppColors._();

  /// 主色 — 紫蓝色
  static const Color primary = Color(0xFF7C5CFC);

  /// 深色背景
  static const Color background = Color(0xFF1A1A2E);

  /// 卡片 / 表面色
  static const Color surface = Color(0xFF16213E);

  /// 用户消息气泡色（蓝色）
  static const Color userBubble = Color(0xFF4A6CF7);

  /// AI 消息气泡色（深灰）
  static const Color assistantBubble = Color(0xFF2D3748);

  /// 错误 / 警告色
  static const Color error = Color(0xFFFC5C7C);

  /// 常规文字色
  static const Color textPrimary = Color(0xFFE8E8F0);

  /// 次要文字色
  static const Color textSecondary = Color(0xFF8E8E9E);

  /// 输入框背景色
  static const Color inputBackground = Color(0xFF0F3460);
}

/// 全局尺寸常量
abstract class AppDimens {
  AppDimens._();

  /// 统一圆角
  static const double radius = 12.0;

  /// 消息内容字号
  static const double fontSizeContent = 16.0;

  /// 时间/提示字号
  static const double fontSizeHint = 14.0;

  /// 桌面浮动窗口宽度
  static const double desktopWindowWidth = 400.0;

  /// 桌面浮动窗口高度
  static const double desktopWindowHeight = 600.0;
}

/// 全局 Material 3（Material You / 莫奈取色）主题
///
/// 以品牌主色为种子，通过 M3 的 tonalSpot 算法生成整套色调体系，
/// 支持浅色 / 深色两套主题并跟随系统切换。
abstract class AppTheme {
  AppTheme._();

  /// 莫奈取色种子色（品牌紫蓝）
  static const Color seedColor = AppColors.primary;

  /// 应用内置自定义字体族名（在 pubspec.yaml 中声明）
  static const String customFontFamily = 'LingYuFont';

  /// 将设置里保存的主题模式字符串解析为 [ThemeMode]
  static ThemeMode themeModeFrom(String value) {
    switch (value) {
      case 'light':
        return ThemeMode.light;
      case 'dark':
        return ThemeMode.dark;
      default:
        return ThemeMode.system; // 跟随系统
    }
  }

  /// 浅色主题；[fontFamily] 为空时使用系统默认字体
  static ThemeData light({String? fontFamily}) =>
      _build(Brightness.light, fontFamily);

  /// 深色主题；[fontFamily] 为空时使用系统默认字体
  static ThemeData dark({String? fontFamily}) {
    return _build(Brightness.dark, fontFamily);
  }

  /// 生成一套完整的 M3 主题（组件级样式也走语义色，深浅自动适配）
  static ThemeData _build(Brightness brightness, String? fontFamily) {
    // 莫奈取色：种子色 + tonalSpot 算法生成整套 tonal palette
    final colorScheme = ColorScheme.fromSeed(
      seedColor: seedColor,
      brightness: brightness,
      dynamicSchemeVariant: DynamicSchemeVariant.tonalSpot,
    );

    final radius = BorderRadius.circular(AppDimens.radius);

    return ThemeData(
      useMaterial3: true,
      colorScheme: colorScheme,
      fontFamily: fontFamily,
      scaffoldBackgroundColor: colorScheme.surface,
      appBarTheme: AppBarTheme(
        backgroundColor: colorScheme.surfaceContainer,
        surfaceTintColor: Colors.transparent,
        centerTitle: true,
        elevation: 0,
        titleTextStyle: TextStyle(
          color: colorScheme.onSurface,
          fontSize: 18,
          fontWeight: FontWeight.w600,
        ),
        iconTheme: IconThemeData(color: colorScheme.onSurfaceVariant),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: colorScheme.surfaceContainerHighest,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 16,
          vertical: 12,
        ),
        border: OutlineInputBorder(
          borderRadius: radius,
          borderSide: BorderSide.none,
        ),
        hintStyle: TextStyle(color: colorScheme.onSurfaceVariant),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: colorScheme.surfaceContainerHigh,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(borderRadius: radius),
      ),
      snackBarTheme: SnackBarThemeData(
        backgroundColor: colorScheme.inverseSurface,
        contentTextStyle: TextStyle(color: colorScheme.onInverseSurface),
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: radius),
      ),
      cardTheme: CardThemeData(
        color: colorScheme.surfaceContainerLow,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(borderRadius: radius),
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          shape: RoundedRectangleBorder(borderRadius: radius),
          textStyle: const TextStyle(fontSize: 16),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          shape: RoundedRectangleBorder(borderRadius: radius),
        ),
      ),
      segmentedButtonTheme: SegmentedButtonThemeData(
        style: SegmentedButton.styleFrom(
          shape: RoundedRectangleBorder(borderRadius: radius),
        ),
      ),
      textSelectionTheme: TextSelectionThemeData(
        cursorColor: colorScheme.primary,
        selectionColor: colorScheme.primary.withValues(alpha: 0.3),
        selectionHandleColor: colorScheme.primary,
      ),
    );
  }
}
