import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart' show rootBundle;
import 'package:tray_manager/tray_manager.dart';
import '../../utils/platform_utils.dart';

/// 系统托盘服务（仅桌面端启用）
///
/// 提供：托盘图标常驻、左键单击唤起灵羽、
/// 右键菜单（显示 / 隐藏 / 退出）。
class TrayService with TrayListener {
  TrayService._();

  /// 单例
  static final TrayService instance = TrayService._();

  bool _initialized = false;

  Future<void> Function()? _onShow;
  VoidCallback? _onHide;
  VoidCallback? _onExit;

  /// 初始化托盘图标与菜单
  ///
  /// - [onShow]：显示灵羽（含聚焦模糊模式）
  /// - [onHide]：隐藏灵羽
  /// - [onExit]：真正退出应用
  Future<void> init({
    required Future<void> Function() onShow,
    required VoidCallback onHide,
    required VoidCallback onExit,
  }) async {
    if (_initialized || !PlatformUtils.isDesktop) return;
    _initialized = true;
    _onShow = onShow;
    _onHide = onHide;
    _onExit = onExit;

    try {
      // 1. 把内置图标解压到固定临时路径（Windows 托盘要求 .ico 文件路径；
      //    固定文件名避免每次启动都累积垃圾文件）
      final iconFile = File(
        '${Directory.systemTemp.path}${Platform.pathSeparator}lingyu_tray_icon.ico',
      );
      final data = await rootBundle.load('assets/tray_icon.ico');
      await iconFile.writeAsBytes(
        data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes),
        flush: true,
      );

      // 2. 设置图标与悬浮提示
      await trayManager.setIcon(iconFile.path);
      await trayManager.setToolTip('灵羽 - AI 聊天助手');

      // 3. 右键菜单
      await trayManager.setContextMenu(
        Menu(
          items: [
            MenuItem(key: 'show', label: '显示灵羽'),
            MenuItem(key: 'hide', label: '隐藏灵羽'),
            MenuItem.separator(),
            MenuItem(key: 'exit', label: '退出灵羽'),
          ],
        ),
      );

      // 4. 注册事件监听
      trayManager.addListener(this);
    } catch (_) {
      // 托盘初始化失败不阻塞应用启动（仅影响托盘功能）
      _initialized = false;
    }
  }

  /// 销毁托盘图标（退出应用前调用）
  Future<void> dispose() async {
    if (!_initialized) return;
    _initialized = false;
    trayManager.removeListener(this);
    await trayManager.destroy();
  }

  // ===== 托盘事件回调 =====

  @override
  void onTrayIconMouseDown() {
    // 左键单击托盘图标：唤起灵羽
    _onShow?.call();
  }

  @override
  void onTrayIconRightMouseDown() {
    // 右键单击托盘图标：手动弹出上下文菜单（Windows 不会自动弹出）
    trayManager.popUpContextMenu();
  }

  @override
  void onTrayMenuItemClick(MenuItem menuItem) {
    switch (menuItem.key) {
      case 'show':
        _onShow?.call();
        break;
      case 'hide':
        _onHide?.call();
        break;
      case 'exit':
        _onExit?.call();
        break;
    }
  }
}
