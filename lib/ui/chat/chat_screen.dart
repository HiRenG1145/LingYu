import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter/services.dart';
import '../../core/providers/chat_provider.dart';
import '../../core/services/ai_content_parser.dart';
import '../../core/services/dialog_instruction.dart';
import '../../core/services/voice_service.dart';
import '../../utils/constants.dart';
import '../../utils/platform_utils.dart';
import '../settings/settings_screen.dart';
import 'widgets/action_dialogs.dart';
import 'widgets/message_bubble.dart';
import 'widgets/quick_buttons.dart';
import 'widgets/loading_indicator.dart';

/// 聊天主界面（双端共用）
///
/// 桌面端：嵌入 [FloatingWindow] 中显示。
/// 移动端：作为 MaterialApp 的 home 全屏显示。
class ChatScreen extends ConsumerStatefulWidget {
  const ChatScreen({
    super.key,
    this.onStartWindowDrag,
    this.onOpenSettings,
  });

  /// 桌面端窗口拖拽回调（由 [FloatingWindow] 注入，移动端为 null）
  final VoidCallback? onStartWindowDrag;

  /// 沉浸模式下打开设置页的回调（非空时优先使用，避免全屏覆盖面板）
  final VoidCallback? onOpenSettings;

  @override
  ConsumerState<ChatScreen> createState() => _ChatScreenState();
}

class _ChatScreenState extends ConsumerState<ChatScreen> {
  final _textController = TextEditingController();
  final _scrollController = ScrollController();
  bool _showScrollToBottom = false;
  bool _isListening = false; // 语音识别中
  bool _expectCopyConfirm = false; // 快捷指令完成后是否询问复制
  late final VoiceService _voiceService;

  @override
  void initState() {
    super.initState();
    // 在 initState 中缓存服务实例，dispose 时不能再使用 ref
    _voiceService = ref.read(voiceServiceProvider);
    // 加载历史消息
    WidgetsBinding.instance.addPostFrameCallback((_) {
      ref.read(chatProvider.notifier).loadHistory();
    });
    _scrollController.addListener(_onScroll);

    // 监听加载结束：快捷指令（写作辅助）完成后弹出复制确认
    ref.listenManual(
      chatProvider.select((s) => s.isLoading),
      (previous, next) {
        if (previous == true && next == false && _expectCopyConfirm) {
          _expectCopyConfirm = false;
          final chatState = ref.read(chatProvider);
          // AI 触发了弹窗（等待确认）时不弹复制确认
          if (chatState.pendingDialog == null) {
            final messages = chatState.messages;
            if (messages.isNotEmpty) {
              final last = messages.last;
              if (last.isAssistant && last.content.trim().isNotEmpty) {
                _askCopyToClipboard(last.content);
              }
            }
          }
        }
      },
    );
  }

  @override
  void dispose() {
    // 页面销毁时停止语音识别
    _voiceService.stopListening();
    _textController.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  /// 监听滚动位置，控制"回到底部"按钮的显示
  void _onScroll() {
    final shouldShow = _scrollController.hasClients &&
        _scrollController.position.pixels <
            _scrollController.position.maxScrollExtent - 100;
    if (shouldShow != _showScrollToBottom) {
      setState(() => _showScrollToBottom = shouldShow);
    }
  }

  /// 滚动到底部
  void _scrollToBottom() {
    if (_scrollController.hasClients) {
      _scrollController.animateTo(
        _scrollController.position.maxScrollExtent,
        duration: const Duration(milliseconds: 300),
        curve: Curves.easeOut,
      );
    }
  }

  /// 发送普通消息
  void _sendMessage() {
    final text = _textController.text.trim();
    if (text.isEmpty) return;
    // 斜杠命令：/clear 一键清除聊天记录（不发请求）
    if (text.toLowerCase() == '/clear') {
      _clearHistory();
      return;
    }
    ref.read(chatProvider.notifier).sendMessage(text);
  }

  /// 一键清除聊天记录（AppBar 按钮 / /clear 命令共用）
  Future<void> _clearHistory() async {
    final result = await showAgreeDialog(
      context,
      message: '是否清除全部聊天记录？此操作不可恢复。',
      allowCustomInput: false,
    );
    if (result == null || !mounted) return;
    if (result.agreed) {
      await ref.read(chatProvider.notifier).clearHistory();
      if (mounted) _showSnack('聊天记录已清除');
    }
  }

  /// 快捷指令点击（对应 lingyu-message.md 工作流）
  ///
  /// 1. 获取源文本：输入框为空时自动读剪贴板
  /// 2. OptionsDialog 确认功能参数（预设选项 + 自定义输入）
  /// 3. 发送（模板填充功能名与确认结果）
  Future<void> _onQuickAction(QuickAction action) async {
    var text = _textController.text.trim();

    // 第一步：获取源文本（优先输入框；为空则读剪贴板）
    if (text.isEmpty) {
      final clipboard = await Clipboard.getData(Clipboard.kTextPlain);
      if (!mounted) return;
      final clipText = clipboard?.text?.trim() ?? '';
      if (clipText.isEmpty) {
        _showSnack('请先输入或复制要处理的文本');
        return;
      }
      text = clipText;
      _textController.text = text;
      _textController.selection =
          TextSelection.collapsed(offset: text.length);
      ref.read(chatProvider.notifier).updateInput(text);
      _showSnack('已从剪贴板读取');
    }

    // 第二步：OptionsDialog 确认功能参数
    final result = await showOptionsDialog(
      context,
      options: action.dialogOptions,
      defaultIndex: 0,
      allowCustomInput: true,
    );
    if (result == null || !mounted) return;

    // 自定义文本优先；否则采用选中的预设选项
    final detail = result.customText.isNotEmpty
        ? result.customText
        : result.selectedIndexes
            .map((i) => action.dialogOptions[i])
            .join('、');

    // 第三步：发送（完成后由监听器弹出复制确认）
    _expectCopyConfirm = true;
    ref.read(chatProvider.notifier).sendQuickAction(
          text,
          action.function,
          detail: detail,
        );
  }

  /// 复制确认（对应 lingyu-message.md 工作流第五步）
  Future<void> _askCopyToClipboard(String content) async {
    if (!mounted) return;
    final result = await showAgreeDialog(
      context,
      message: '是否将 AI 回复复制到剪贴板？',
      allowCustomInput: true,
    );
    if (result == null || !mounted) return;
    if (result.agreed) {
      // 只复制 <Start> 与 <End> 之间的最终文本，不复制完整对话
      final parsed = parseAiContent(content);
      await Clipboard.setData(ClipboardData(text: parsed.finalText));
      if (mounted) _showSnack('已复制到剪贴板');
    }
  }

  /// 展示 AI 通过 `<Dialog>` 指令请求的确认弹窗，并把结果回传继续对话
  Future<void> _showPendingDialog(PendingDialog pending) async {
    if (!mounted) return;

    if (pending.type == PendingDialogType.options) {
      final result = await showOptionsDialog(
        context,
        options: pending.options,
        allowMultiple: pending.allowMultiple,
        defaultIndex: pending.defaultIndex,
      );
      if (!mounted) return;
      ref.read(chatProvider.notifier).submitDialogResult(
            result == null
                ? const DialogResult(cancelled: true)
                : DialogResult(
                    selectedIndexes: result.selectedIndexes,
                    customText: result.customText,
                  ),
          );
    } else {
      final result = await showAgreeDialog(
        context,
        message: pending.message,
        allowCustomInput: true,
      );
      if (!mounted) return;
      ref.read(chatProvider.notifier).submitDialogResult(
            result == null
                ? const DialogResult(cancelled: true)
                : DialogResult(
                    agreed: result.agreed,
                    customNote: result.customNote,
                  ),
          );
    }
  }

  /// 轻提示
  void _showSnack(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message), duration: const Duration(seconds: 2)),
    );
  }

  /// 打开设置页面
  void _openSettings() {
    // 沉浸模式：在面板内切换到设置页（保持面板尺寸）
    final onOpenSettings = widget.onOpenSettings;
    if (onOpenSettings != null) {
      onOpenSettings();
      return;
    }
    Navigator.of(context).push(
      MaterialPageRoute(builder: (_) => const SettingsScreen()),
    );
  }

  @override
  Widget build(BuildContext context) {
    final chatState = ref.watch(chatProvider);
    final isLoading = chatState.isLoading;
    final colorScheme = Theme.of(context).colorScheme;
    final enableThinking = ref.watch(settingsProvider).enableThinking;

    // 监听 AI 主动触发的弹窗指令
    ref.listen(
      chatProvider.select((s) => s.pendingDialog),
      (previous, next) {
        if (next != null) {
          WidgetsBinding.instance.addPostFrameCallback((_) {
            _showPendingDialog(next);
          });
        }
      },
    );

    // 新消息到来时自动滚动到底部
    WidgetsBinding.instance.addPostFrameCallback((_) => _scrollToBottom());

    return Scaffold(
      // 桌面端：整个标题栏作为窗口拖拽区域（GestureDetector 只拦截拖动手势，
      // 不干扰右侧设置按钮的点击）
      appBar: PreferredSize(
        preferredSize: const Size.fromHeight(kToolbarHeight),
        child: GestureDetector(
          behavior: HitTestBehavior.translucent,
          onPanStart: (_) => widget.onStartWindowDrag?.call(),
          child: AppBar(
            title: const Text('灵羽'),
            actions: [
              IconButton(
                icon: const Icon(Icons.delete_sweep_rounded),
                onPressed: _clearHistory,
                tooltip: '清除聊天记录',
              ),
              IconButton(
                icon: const Icon(Icons.settings_rounded),
                onPressed: _openSettings,
                tooltip: '设置',
              ),
            ],
          ),
        ),
      ),
      body: Column(
        children: [
          // 消息列表
          Expanded(
            child: chatState.messages.isEmpty
                ? _buildEmptyHint()
                : ListView.builder(
                    controller: _scrollController,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 16,
                    ),
                    itemCount: chatState.messages.length,
                    itemBuilder: (context, index) {
                      return MessageBubble(
                        // 使用消息 id 作为 key，确保动画正确触发
                        key: ValueKey(chatState.messages[index].id),
                        message: chatState.messages[index],
                        showThinking: enableThinking,
                      );
                    },
                  ),
          ),

          // 加载指示器（模拟 AI 正在输入）
          if (isLoading)
            Padding(
              padding: const EdgeInsets.fromLTRB(24, 2, 24, 8),
              child: Align(
                alignment: Alignment.centerLeft,
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 10,
                  ),
                  decoration: BoxDecoration(
                    color: colorScheme.surfaceContainerHigh,
                    borderRadius: BorderRadius.circular(AppDimens.radius),
                  ),
                  child: const LoadingIndicator(),
                ),
              ),
            ),

          // 快捷指令按钮
          QuickButtons(
            isEnabled: !isLoading,
            onAction: _onQuickAction,
          ),

          // 输入框区域
          _buildInputArea(isLoading),
        ],
      ),

      // "回到底部"浮动按钮
      floatingActionButton: _showScrollToBottom
          ? FloatingActionButton.small(
              onPressed: _scrollToBottom,
              backgroundColor: colorScheme.primary,
              foregroundColor: colorScheme.onPrimary,
              child: const Icon(Icons.arrow_downward_rounded),
            )
          : null,
    );
  }

  /// 空状态提示
  Widget _buildEmptyHint() {
    final colorScheme = Theme.of(context).colorScheme;
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Container(
            width: 88,
            height: 88,
            decoration: BoxDecoration(
              color: colorScheme.primaryContainer.withValues(alpha: 0.6),
              shape: BoxShape.circle,
            ),
            child: Icon(
              Icons.chat_bubble_outline_rounded,
              size: 44,
              color: colorScheme.onPrimaryContainer,
            ),
          ),
          const SizedBox(height: 20),
          Text(
            '开始聊天吧',
            style: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.w600,
              color: colorScheme.onSurface,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            '输入消息或使用下方的快捷指令',
            style: TextStyle(
              fontSize: AppDimens.fontSizeHint,
              color: colorScheme.onSurfaceVariant,
            ),
          ),
        ],
      ),
    );
  }

  /// 底部输入区域
  Widget _buildInputArea(bool isLoading) {
    final colorScheme = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 14),
      decoration: BoxDecoration(
        color: colorScheme.surfaceContainer,
        border: Border(
          top: BorderSide(color: colorScheme.outlineVariant, width: 0.8),
        ),
      ),
      child: SafeArea(
        child: Row(
          children: [
            // 输入框
            Expanded(
              child: TextField(
                controller: _textController,
                enabled: !isLoading,
                style: TextStyle(
                  fontSize: AppDimens.fontSizeContent,
                  color: colorScheme.onSurface,
                ),
                decoration: InputDecoration(
                  hintText: '输入消息...',
                ),
                maxLines: 4,
                minLines: 1,
                textInputAction: TextInputAction.send,
                onSubmitted: (_) => _sendMessage(),
              ),
            ),
            const SizedBox(width: 10),
            // 移动端：语音按钮；桌面端：发送按钮
            if (PlatformUtils.isMobile)
              _buildVoiceButton()
            else
              _buildSendButton(isLoading),
          ],
        ),
      ),
    );
  }

  /// 语音输入按钮（移动端）
  Widget _buildVoiceButton() {
    final colorScheme = Theme.of(context).colorScheme;
    // 监听中：显示红色停止按钮，点击后结束识别
    final isListening = _isListening;
    return IconButton.filled(
      onPressed: _onVoiceButtonPressed,
      tooltip: isListening ? '停止语音输入' : '语音输入',
      style: IconButton.styleFrom(
        backgroundColor:
            isListening ? colorScheme.error : colorScheme.primary,
        foregroundColor:
            isListening ? colorScheme.onError : colorScheme.onPrimary,
      ),
      icon: Icon(isListening ? Icons.stop_rounded : Icons.mic_rounded),
    );
  }

  /// 语音按钮点击逻辑：开始 / 停止语音识别
  Future<void> _onVoiceButtonPressed() async {
    final voiceService = ref.read(voiceServiceProvider);

    if (_isListening) {
      // 正在监听：停止识别，识别结果会自动回填
      await voiceService.stopListening();
      return;
    }

    setState(() => _isListening = true);
    final result = await voiceService.startListening();
    if (!mounted) return;
    setState(() => _isListening = false);

    // 识别结果自动填入输入框
    if (result != null && result.isNotEmpty) {
      _textController.text = result;
      _textController.selection =
          TextSelection.collapsed(offset: result.length);
      ref.read(chatProvider.notifier).updateInput(result);
    }
  }

  /// 发送按钮（桌面端）
  Widget _buildSendButton(bool isLoading) {
    final colorScheme = Theme.of(context).colorScheme;
    return IconButton.filled(
      onPressed: isLoading ? null : _sendMessage,
      tooltip: '发送',
      style: IconButton.styleFrom(
        backgroundColor: colorScheme.primary,
        foregroundColor: colorScheme.onPrimary,
        disabledBackgroundColor: colorScheme.primary.withValues(alpha: 0.4),
        disabledForegroundColor:
            colorScheme.onPrimary.withValues(alpha: 0.6),
      ),
      icon: isLoading
          ? SizedBox(
              width: 20,
              height: 20,
              child: CircularProgressIndicator(
                strokeWidth: 2,
                color: colorScheme.onPrimary,
              ),
            )
          : const Icon(Icons.send_rounded),
    );
  }
}
