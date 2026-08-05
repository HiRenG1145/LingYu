import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'core/providers/chat_provider.dart';
import 'core/providers/settings_provider.dart';
import 'core/services/api_service.dart';
import 'core/services/storage_service.dart';
import 'core/services/tray_service.dart';
import 'ui/chat/chat_screen.dart';
import 'ui/desktop/floating_window.dart';
import 'utils/constants.dart';
import 'utils/platform_utils.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // 初始化本地存储（Hive）
  final storageService = StorageService();
  await storageService.init();

  // 共享服务实例
  final apiService = ApiService();

  runApp(
    ProviderScope(
      overrides: [
        // 注入初始化后的服务实例
        storageServiceProvider.overrideWithValue(storageService),
        apiServiceProvider.overrideWithValue(apiService),
        // 设置：启动时从 Hive 自动加载
        settingsProvider.overrideWith(
          (ref) => SettingsProvider(storageService: storageService),
        ),
        // 聊天：每次发送时读取最新设置（settingsReader），
        // 这样设置页修改的 API Key / 模型 / Base URL 立即可用
        chatProvider.overrideWith(
          (ref) => ChatProvider(
            apiService: apiService,
            storageService: storageService,
            settingsReader: () => ref.read(settingsProvider),
          ),
        ),
      ],
      child: PlatformUtils.isDesktop
          ? const FloatingWindow() // 桌面端：浮动小窗
          : const MobileApp(), // 移动端：全屏聊天
    ),
  );

  // 桌面端：注册全局快捷键、配置浮动窗口（仅 Windows / macOS / Linux）
  if (PlatformUtils.isDesktop) {
    await DesktopWindowManager.instance.setup();
    // 系统托盘：图标常驻，左键唤起，右键菜单（显示 / 隐藏 / 退出）
    await TrayService.instance.init(
      onShow: () => DesktopWindowManager.instance.showWindow(),
      onHide: () => DesktopWindowManager.instance.hideWindow(),
      onExit: () async {
        // 先销毁托盘图标，再真正退出进程
        await TrayService.instance.dispose();
        DesktopWindowManager.instance.quitApp();
      },
    );
  }
}

/// 移动端 MaterialApp（全屏聊天）
class MobileApp extends ConsumerWidget {
  const MobileApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // 跟随设置里的主题模式（跟随系统 / 浅色 / 深色）
    final settings = ref.watch(settingsProvider);
    final themeMode = AppTheme.themeModeFrom(settings.themeMode);
    // 自定义字体开关：开启则用内置字体，关闭跟随系统默认
    final fontFamily =
        settings.useCustomFont ? AppTheme.customFontFamily : null;
    return MaterialApp(
      title: '灵羽',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light(fontFamily: fontFamily), // Material 3 浅色主题
      darkTheme: AppTheme.dark(fontFamily: fontFamily), // Material 3 深色主题
      themeMode: themeMode,
      home: const ChatScreen(),
    );
  }
}
