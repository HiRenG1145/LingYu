import 'dart:io' show Platform;
import 'package:flutter/foundation.dart';

/// 平台判断工具
///
/// 用于实现桌面端/移动端的差异化逻辑。
abstract class PlatformUtils {
  PlatformUtils._();

  /// 是否为桌面端（Windows / macOS / Linux）
  static bool get isDesktop =>
      !kIsWeb && (Platform.isWindows || Platform.isMacOS || Platform.isLinux);

  /// 是否为移动端（Android / iOS）
  static bool get isMobile => !kIsWeb && (Platform.isAndroid || Platform.isIOS);

  /// 是否为 Windows 桌面
  static bool get isWindows => !kIsWeb && Platform.isWindows;

  /// 是否为 macOS
  static bool get isMacOS => !kIsWeb && Platform.isMacOS;

  /// 全平台快捷组合键文本（用于提示显示）
  static String get shortcutLabel {
    if (isMacOS) return 'Cmd+Shift+Space';
    return 'Ctrl+Shift+Space';
  }
}
