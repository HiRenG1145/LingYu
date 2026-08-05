import 'dart:ui' as ui;
import 'dart:io' show Platform;

import 'package:bitsdojo_window/bitsdojo_window.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:hotkey_manager/hotkey_manager.dart';
import 'package:win32/win32.dart';
import '../../core/providers/chat_provider.dart' show settingsProvider;
import '../../core/services/screen_capture.dart';
import '../../utils/constants.dart';
import '../../utils/platform_utils.dart';
import '../chat/chat_screen.dart';

/// 桌面端浮动窗口入口
///
/// 由全局快捷键（Ctrl/Cmd+Shift+Space）唤起。
/// - 普通模式：右下角 400×600 无边框悬浮小窗；
/// - 聚焦模糊模式（设置中可关闭）：窗口铺满屏幕，背景为模糊的屏幕画面，
///   中央是清晰的聊天面板（"屏幕模糊、软件清晰"的聚焦样式）。
class FloatingWindow extends ConsumerWidget {
  const FloatingWindow({super.key});

  /// 聊天界面全局 Key：普通/聚焦两种布局切换时保持状态不丢失
  static final GlobalKey<State<ChatScreen>> _chatKey =
      GlobalKey<State<ChatScreen>>();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // 跟随设置里的主题模式（跟随系统 / 浅色 / 深色）
    final settings = ref.watch(settingsProvider);
    final themeMode = AppTheme.themeModeFrom(settings.themeMode);
    // 自定义字体开关：开启则用内置字体，关闭跟随系统默认
    final fontFamily =
        settings.useCustomFont ? AppTheme.customFontFamily : null;

    // 注入"聚焦模糊"开关读取器：设置页修改后，下次快捷键唤起立即生效
    DesktopWindowManager.instance.attachFocusEnabledReader(
      () => ref.read(settingsProvider).enableFocusBlur,
    );

    return MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light(fontFamily: fontFamily), // Material 3 浅色主题
      darkTheme: AppTheme.dark(fontFamily: fontFamily), // Material 3 深色主题
      themeMode: themeMode,
      home: ValueListenableBuilder<bool>(
        valueListenable: DesktopWindowManager.instance.focusMode,
        builder: (context, isFocusMode, _) {
          if (isFocusMode) {
            // 聚焦模式：模糊屏幕为背景，中央是清晰的聊天面板
            return _FocusBackdrop(
              child: ChatScreen(
                key: _chatKey,
                onStartWindowDrag: null, // 聚焦模式下窗口不可拖拽
              ),
            );
          }
          return ChatScreen(
            key: _chatKey,
            onStartWindowDrag: DesktopWindowManager.instance.startDragging,
          );
        },
      ),
    );
  }
}

/// 聚焦模糊背景：模糊的屏幕截图 + 暗色遮罩 + 中央清晰面板
class _FocusBackdrop extends StatelessWidget {
  const _FocusBackdrop({required this.child});

  /// 中央面板内容（聊天界面）
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final manager = DesktopWindowManager.instance;

    return ValueListenableBuilder<ui.Image?>(
      valueListenable: manager.focusBackground,
      builder: (context, background, _) {
        return Stack(
          fit: StackFit.expand,
          children: [
            // 1. 模糊的屏幕画面（聚焦样式）
            if (background != null)
              ImageFiltered(
                imageFilter: ui.ImageFilter.blur(sigmaX: 28, sigmaY: 28),
                child: FittedBox(
                  fit: BoxFit.cover,
                  child: RawImage(image: background),
                ),
              )
            else
              ColoredBox(color: colorScheme.surface),

            // 2. 暗色遮罩：进一步压暗背景，突出中间的软件面板
            ColoredBox(color: Colors.black.withValues(alpha: 0.32)),

            // 3. 点击空白区域退出聚焦
            GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: manager.hideWindow,
            ),

            // 4. 右上角关闭按钮
            Positioned(
              top: 24,
              right: 24,
              child: Material(
                color: colorScheme.surfaceContainerHigh.withValues(alpha: 0.9),
                shape: const CircleBorder(),
                elevation: 4,
                shadowColor: Colors.black,
                child: IconButton(
                  tooltip: '退出聚焦',
                  onPressed: manager.hideWindow,
                  icon: const Icon(Icons.close_rounded),
                ),
              ),
            ),

            // 5. 中央清晰面板（软件本体）
            Center(
              child: LayoutBuilder(
                builder: (context, constraints) {
                  final panelWidth =
                      (constraints.maxWidth * 0.72).clamp(360.0, 520.0);
                  final panelHeight =
                      (constraints.maxHeight * 0.78).clamp(560.0, 760.0);
                  return Material(
                    elevation: 24,
                    shadowColor: Colors.black,
                    borderRadius: BorderRadius.circular(24),
                    clipBehavior: Clip.antiAlias,
                    color: colorScheme.surfaceContainerLow,
                    child: SizedBox(
                      width: panelWidth.toDouble(),
                      height: panelHeight.toDouble(),
                      child: child,
                    ),
                  );
                },
              ),
            ),
          ],
        );
      },
    );
  }
}

/// 桌面浮动窗口管理器（仅桌面端调用，移动端绝不触发）
///
/// 负责：注册全局快捷键、配置 400x600 无边框窗口、显示/隐藏切换、
/// 聚焦模糊模式（最大化窗口 + 模糊屏幕背景）。
class DesktopWindowManager {
  DesktopWindowManager._();

  /// 单例
  static final DesktopWindowManager instance = DesktopWindowManager._();

  bool _ready = false;
  AppLifecycleListener? _lifecycleListener;

  /// 是否处于聚焦模糊模式（UI 监听此值切换布局）
  final ValueNotifier<bool> focusMode = ValueNotifier(false);

  /// 聚焦模式下的背景截图（null 表示尚未捕获）
  final ValueNotifier<ui.Image?> focusBackground = ValueNotifier(null);

  /// 读取"聚焦模糊"设置开关（由 FloatingWindow 注入）
  bool Function()? _focusEnabledReader;

  /// 注入设置读取器（设置页修改后每次 build 都会刷新）
  void attachFocusEnabledReader(bool Function() reader) {
    _focusEnabledReader = reader;
  }

  /// 桌面端初始化（由 main() 在 runApp 之后调用）
  Future<void> setup() async {
    // 1. 注册全局快捷键 Ctrl+Shift+Space（macOS 为 Cmd+Shift+Space）
    final modifiers = <HotKeyModifier>[
      PlatformUtils.isMacOS ? HotKeyModifier.meta : HotKeyModifier.control,
      HotKeyModifier.shift,
    ];
    await hotKeyManager.unregisterAll();
    await hotKeyManager.register(
      HotKey(
        key: PhysicalKeyboardKey.space,
        modifiers: modifiers,
        scope: HotKeyScope.system, // 系统级：窗口隐藏时也能响应
      ),
      keyDownHandler: (_) => toggleWindow(),
    );

    // 2. 配置窗口：400x600、右下角弹出。
    //    无边框（BDW_CUSTOM_FRAME）与启动隐藏（BDW_HIDE_ON_STARTUP）
    //    在 windows/runner/main.cpp 的原生侧配置；置顶见该文件 SetWindowPos。
    doWhenWindowReady(() {
      const initialSize = Size(
        AppDimens.desktopWindowWidth,
        AppDimens.desktopWindowHeight,
      );
      appWindow.size = initialSize;
      appWindow.minSize = initialSize;
      appWindow.maxSize = initialSize;
      appWindow.alignment = Alignment.bottomRight;
      appWindow.title = '灵羽';
      // 初始隐藏：App 启动时不显示窗口，等待快捷键唤起
      appWindow.hide();
      _ready = true;
    });

    // 3. 失去焦点自动隐藏（不退出进程）
    _lifecycleListener ??= AppLifecycleListener(
      onInactive: () {
        // 桌面端：窗口失焦（点击其它应用）时立即隐藏
        if (PlatformUtils.isDesktop) {
          hideWindow();
        }
      },
    );
  }

  /// 快捷键切换：窗口可见（含聚焦模式）→ 隐藏；隐藏 → 按设置唤起
  void toggleWindow() {
    if (!_ready) return;
    if (focusMode.value || appWindow.isVisible) {
      hideWindow();
    } else {
      showWindow();
    }
  }

  /// 显示浮动窗口
  ///
  /// 开启"聚焦模糊"时：捕获屏幕 → 最大化窗口 → 进入聚焦模式；
  /// 关闭时：以普通小窗显示在右下角。
  Future<void> showWindow() async {
    if (!_ready) return;

    final focusEnabled = _focusEnabledReader?.call() ?? false;
    if (!focusEnabled) {
      _exitFocusMode();
      appWindow.alignment = Alignment.bottomRight;
      appWindow.show();
      return;
    }
    await _enterFocusMode();
  }

  /// 进入聚焦模糊模式
  Future<void> _enterFocusMode() async {
    // 窗口尚未显示，此时截屏不会把本窗口拍进去
    final shot = await ScreenCaptureService.instance.capturePrimaryScreen();
    if (shot == null) {
      // 截屏失败：降级为普通悬浮窗，保证软件可用
      appWindow.alignment = Alignment.bottomRight;
      appWindow.show();
      return;
    }
    focusBackground.value = shot;

    // 通知原生层放开窗口尺寸限制，允许最大化铺满屏幕
    _setNativeFocusLimit(true);

    // 先回到普通小窗状态，再覆盖整个屏幕（含任务栏区域）
    appWindow.size = const Size(
      AppDimens.desktopWindowWidth,
      AppDimens.desktopWindowHeight,
    );
    appWindow.alignment = Alignment.bottomRight;

    final screenSize = ScreenCaptureService.instance.primaryScreenSize();
    if (screenSize != null) {
      // 直接铺满全屏物理像素（任务栏也被盖住）
      appWindow.rect = Rect.fromLTWH(
        0,
        0,
        screenSize.width,
        screenSize.height,
      );
    } else {
      // 兜底：拿不到屏幕尺寸时退化为最大化（只到工作区）
      appWindow.maximize();
    }
    appWindow.show();

    focusMode.value = true;
  }

  /// 退出聚焦模糊模式（恢复右下角小窗；不主动隐藏窗口）
  void _exitFocusMode() {
    if (!focusMode.value && focusBackground.value == null) return;
    focusMode.value = false;
    focusBackground.value = null;
    // 恢复原生层的窗口尺寸限制（400×600 固定小窗）
    _setNativeFocusLimit(false);
    if (appWindow.isMaximized) appWindow.restore();
    appWindow.size = const Size(
      AppDimens.desktopWindowWidth,
      AppDimens.desktopWindowHeight,
    );
    appWindow.alignment = Alignment.bottomRight;
  }

  /// 隐藏浮动窗口（不退出进程）
  void hideWindow() {
    if (!_ready) return;
    _exitFocusMode();
    if (appWindow.isVisible) appWindow.hide();
  }

  /// 启动窗口拖拽（由标题栏 GestureDetector 触发）
  void startDragging() {
    if (!_ready) return;
    appWindow.startDragging();
  }

  /// 通知 windows/runner/main.cpp 的原生 subclass 开启/关闭聚焦模式
  ///
  /// 开启时 WM_GETMINMAXINFO 不再限制窗口大小，窗口才能最大化铺满屏幕。
  void _setNativeFocusLimit(bool enabled) {
    if (!Platform.isWindows) return;
    final hwnd = appWindow.handle;
    if (hwnd == null) return;
    SendMessage(hwnd, WM_APP + 1, enabled ? 1 : 0, 0);
  }
}
