import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/providers/chat_provider.dart' show settingsProvider, chatProvider;
import '../../utils/constants.dart';

/// 设置页面
///
/// 包含：API Key、模型标识符、Base URL、主题模式、清空历史。
class SettingsScreen extends ConsumerStatefulWidget {
  const SettingsScreen({super.key, this.onBack});

  /// 沉浸模式下显示的返回按钮回调（普通模式由 Navigator 提供返回）
  final VoidCallback? onBack;

  @override
  ConsumerState<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends ConsumerState<SettingsScreen> {
  late TextEditingController _apiKeyController;
  late TextEditingController _modelController;
  late TextEditingController _baseUrlController;
  late String _themeMode;
  late bool _enableThinking;
  late bool _useCustomFont;
  late bool _enableFocusBlur;
  bool _obscureApiKey = true;

  @override
  void initState() {
    super.initState();
    final settings = ref.read(settingsProvider);
    _apiKeyController = TextEditingController(text: settings.apiKey);
    _modelController = TextEditingController(text: settings.model);
    _baseUrlController = TextEditingController(text: settings.baseUrl);
    _themeMode = settings.themeMode;
    _enableThinking = settings.enableThinking;
    _useCustomFont = settings.useCustomFont;
    _enableFocusBlur = settings.enableFocusBlur;
  }

  @override
  void dispose() {
    _apiKeyController.dispose();
    _modelController.dispose();
    _baseUrlController.dispose();
    super.dispose();
  }

  /// 保存设置
  Future<void> _saveSettings() async {
    final notifier = ref.read(settingsProvider.notifier);
    await notifier.setApiKey(_apiKeyController.text.trim());
    // 模型标识符由用户自定义；留空时回退默认值
    final model = _modelController.text.trim();
    await notifier.setModel(model.isEmpty ? 'deepseek-v4-flash' : model);
    await notifier.setBaseUrl(_baseUrlController.text.trim());

    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('设置已保存'),
          duration: Duration(seconds: 2),
        ),
      );
    }
  }

  /// 主题切换：即点即生效（无需等待保存按钮）
  void _onThemeModeChanged(String value) {
    _applyThemeMode(value);
  }

  Future<void> _applyThemeMode(String value) async {
    setState(() => _themeMode = value);
    await ref.read(settingsProvider.notifier).setThemeMode(value);
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('主题已切换'),
          duration: Duration(seconds: 1),
        ),
      );
    }
  }

  /// "启用思考"开关：即点即生效
  void _onEnableThinkingChanged(bool value) {
    _applyEnableThinking(value);
  }

  Future<void> _applyEnableThinking(bool value) async {
    setState(() => _enableThinking = value);
    await ref.read(settingsProvider.notifier).setEnableThinking(value);
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('已更新思考设置'),
          duration: Duration(seconds: 1),
        ),
      );
    }
  }

  /// "自定义字体"开关：即点即生效
  void _onUseCustomFontChanged(bool value) {
    _applyUseCustomFont(value);
  }

  Future<void> _applyUseCustomFont(bool value) async {
    setState(() => _useCustomFont = value);
    await ref.read(settingsProvider.notifier).setUseCustomFont(value);
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('已更新字体设置'),
          duration: Duration(seconds: 1),
        ),
      );
    }
  }

  /// "聚焦模糊"开关：即点即生效
  void _onEnableFocusBlurChanged(bool value) {
    _applyEnableFocusBlur(value);
  }

  Future<void> _applyEnableFocusBlur(bool value) async {
    setState(() => _enableFocusBlur = value);
    await ref.read(settingsProvider.notifier).setEnableFocusBlur(value);
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('已更新聚焦设置'),
          duration: Duration(seconds: 1),
        ),
      );
    }
  }

  /// 清空历史记录
  Future<void> _clearHistory() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('确认清空'),
        content: const Text('确定要清空所有对话历史吗？此操作不可恢复。'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('取消'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(
              '清空',
              style: TextStyle(color: Theme.of(ctx).colorScheme.error),
            ),
          ),
        ],
      ),
    );

    if (confirmed == true) {
      await ref.read(chatProvider.notifier).clearHistory();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('历史记录已清空'),
            duration: Duration(seconds: 2),
          ),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;

    return Scaffold(
      appBar: AppBar(
        title: const Text('设置'),
        leading: widget.onBack == null
            ? null
            : IconButton(
                icon: const Icon(Icons.arrow_back_rounded),
                tooltip: '返回',
                onPressed: widget.onBack,
              ),
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          // ===== API Key 输入 =====
          _buildSectionTitle('API Key'),
          const SizedBox(height: 8),
          _buildFieldCard(
            TextField(
              controller: _apiKeyController,
              obscureText: _obscureApiKey,
              style: TextStyle(color: colorScheme.onSurface),
              decoration: InputDecoration(
                hintText: '输入你的 API Key',
                suffixIcon: IconButton(
                  icon: Icon(
                    _obscureApiKey
                        ? Icons.visibility_off_rounded
                        : Icons.visibility_rounded,
                    color: colorScheme.onSurfaceVariant,
                  ),
                  onPressed: () =>
                      setState(() => _obscureApiKey = !_obscureApiKey),
                  tooltip: _obscureApiKey ? '显示' : '隐藏',
                ),
              ),
            ),
          ),

          const SizedBox(height: 24),

          // ===== 模型标识符（用户自定义） =====
          _buildSectionTitle('模型标识符'),
          const SizedBox(height: 8),
          _buildFieldCard(
            TextField(
              controller: _modelController,
              style: TextStyle(color: colorScheme.onSurface),
              decoration: const InputDecoration(
                hintText: 'deepseek-v4-flash',
                helperText: '自定义模型标识符，如 deepseek-v4-flash',
              ),
            ),
          ),

          const SizedBox(height: 24),

          // ===== API Base URL =====
          _buildSectionTitle('API Base URL'),
          const SizedBox(height: 8),
          _buildFieldCard(
            TextField(
              controller: _baseUrlController,
              style: TextStyle(color: colorScheme.onSurface),
              decoration: const InputDecoration(
                hintText: 'https://api.deepseek.com/anthropic',
              ),
            ),
          ),

          const SizedBox(height: 24),

          // ===== 主题模式（跟随系统 / 浅色 / 深色） =====
          _buildSectionTitle('主题'),
          const SizedBox(height: 8),
          _buildFieldCard(
            SegmentedButton<String>(
              segments: const [
                ButtonSegment(
                  value: 'system',
                  icon: Icon(Icons.brightness_auto_rounded),
                  label: Text('跟随系统'),
                ),
                ButtonSegment(
                  value: 'light',
                  icon: Icon(Icons.light_mode_rounded),
                  label: Text('浅色'),
                ),
                ButtonSegment(
                  value: 'dark',
                  icon: Icon(Icons.dark_mode_rounded),
                  label: Text('深色'),
                ),
              ],
              selected: {_themeMode},
              onSelectionChanged: (selection) {
                // 防御：确保选中集合非空再取首项
                if (selection.isNotEmpty) {
                  _onThemeModeChanged(selection.first);
                }
              },
            ),
          ),

          const SizedBox(height: 24),

          // ===== 启用思考开关 =====
          _buildSectionTitle('思考过程'),
          const SizedBox(height: 8),
          SwitchListTile(
            value: _enableThinking,
            onChanged: _onEnableThinkingChanged,
            title: const Text('启用思考'),
            subtitle: const Text('在对话中显示 AI 的思考过程'),
            secondary: const Icon(Icons.psychology_rounded),
            contentPadding: EdgeInsets.zero,
            tileColor: colorScheme.surfaceContainerLow,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(AppDimens.radius),
            ),
          ),

          const SizedBox(height: 24),

          // ===== 自定义字体开关 =====
          _buildSectionTitle('字体'),
          const SizedBox(height: 8),
          SwitchListTile(
            value: _useCustomFont,
            onChanged: _onUseCustomFontChanged,
            title: const Text('自定义字体'),
            subtitle: const Text('使用应用内置字体，关闭则跟随系统默认'),
            secondary: const Icon(Icons.font_download_rounded),
            contentPadding: EdgeInsets.zero,
            tileColor: colorScheme.surfaceContainerLow,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(AppDimens.radius),
            ),
          ),

          const SizedBox(height: 24),

          // ===== 聚焦模糊开关（仅桌面端生效） =====
          _buildSectionTitle('聚焦'),
          const SizedBox(height: 8),
          SwitchListTile(
            value: _enableFocusBlur,
            onChanged: _onEnableFocusBlurChanged,
            title: const Text('聚焦模糊'),
            subtitle: const Text('快捷键打开时模糊屏幕背景，软件保持清晰'),
            secondary: const Icon(Icons.center_focus_strong_rounded),
            contentPadding: EdgeInsets.zero,
            tileColor: colorScheme.surfaceContainerLow,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(AppDimens.radius),
            ),
          ),

          const SizedBox(height: 32),

          // ===== 保存按钮 =====
          SizedBox(
            height: 48,
            child: ElevatedButton(
              onPressed: _saveSettings,
              child: const Text('保存设置'),
            ),
          ),

          const SizedBox(height: 16),

          // ===== 清空历史按钮 =====
          SizedBox(
            height: 48,
            child: OutlinedButton(
              onPressed: _clearHistory,
              style: OutlinedButton.styleFrom(
                side: BorderSide(color: colorScheme.error),
              ),
              child: Text(
                '清空历史记录',
                style: TextStyle(color: colorScheme.error),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSectionTitle(String title) {
    final colorScheme = Theme.of(context).colorScheme;
    return Text(
      title,
      style: TextStyle(
        fontSize: AppDimens.fontSizeHint,
        color: colorScheme.onSurfaceVariant,
        fontWeight: FontWeight.w600,
      ),
    );
  }

  /// 设置项卡片容器（统一圆角与底色）
  Widget _buildFieldCard(Widget child) {
    final colorScheme = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
      decoration: BoxDecoration(
        color: colorScheme.surfaceContainerLow,
        borderRadius: BorderRadius.circular(AppDimens.radius),
      ),
      child: child,
    );
  }
}
