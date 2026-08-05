import 'dart:async';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../models/message.dart';
import '../models/settings.dart';
import '../services/api_service.dart';
import '../services/dialog_instruction.dart';
import '../services/message_template.dart';
import '../services/storage_service.dart';
import '../services/voice_service.dart';
import 'settings_provider.dart';

/// 全局 Provider 声明
///
/// 集中放在 [chat_provider.dart] 中，避免 UI 层循环引用：
/// - `storageServiceProvider` / `apiServiceProvider`：由 `main()` 注入初始化后的实例
/// - `settingsProvider` / `chatProvider`：由 `main()` 通过 `overrideWith` 注入依赖
/// - `voiceServiceProvider`：语音识别服务（仅移动端实际使用）
final storageServiceProvider = Provider<StorageService>((ref) {
  throw UnimplementedError('StorageService 应在 main() 中通过 ProviderScope 注入');
});

final apiServiceProvider = Provider<ApiService>((ref) => ApiService());

final settingsProvider =
    StateNotifierProvider<SettingsProvider, Settings>((ref) {
  throw UnimplementedError('SettingsProvider 应在 main() 中通过 ProviderScope 注入');
});

final chatProvider =
    StateNotifierProvider<ChatProvider, ChatState>((ref) {
  throw UnimplementedError('ChatProvider 应在 main() 中通过 ProviderScope 注入');
});

final voiceServiceProvider = Provider<VoiceService>((ref) => VoiceService());

/// 聊天状态
class ChatState {
  /// 当前会话的所有消息
  final List<Message> messages;

  /// 是否正在等待 AI 回复
  final bool isLoading;

  /// 错误信息（非空时展示错误提示）
  final String? error;

  /// 输入框当前内容
  final String inputText;

  /// AI 通过 `<Dialog>` 指令请求的待确认弹窗（null 表示无）
  final PendingDialog? pendingDialog;

  const ChatState({
    this.messages = const [],
    this.isLoading = false,
    this.error,
    this.inputText = '',
    this.pendingDialog,
  });

  ChatState copyWith({
    List<Message>? messages,
    bool? isLoading,
    String? error,
    String? inputText,
    PendingDialog? pendingDialog,
  }) {
    return ChatState(
      messages: messages ?? this.messages,
      isLoading: isLoading ?? this.isLoading,
      error: error,
      inputText: inputText ?? this.inputText,
      pendingDialog: pendingDialog,
    );
  }
}

/// 聊天状态管理
///
/// 负责：消息列表维护、发送消息、流式接收 AI 回复、历史持久化。
class ChatProvider extends StateNotifier<ChatState> {
  final ApiService _apiService;
  final StorageService _storageService;

  /// 每次发送时读取最新设置（避免设置页修改后不生效）
  final Settings Function() _settingsReader;

  /// 最近一次发送的功能上下文（Dialog 结果回传时延续）
  String _activeFunction = '自由对话';
  String _activeDetail = '';

  ChatProvider({
    required ApiService apiService,
    required StorageService storageService,
    required Settings Function() settingsReader,
  })  : _apiService = apiService,
        _storageService = storageService,
        _settingsReader = settingsReader,
        super(const ChatState());

  /// 从本地存储加载历史消息（最多 50 条）
  void loadHistory() {
    final messages = _storageService.loadMessages(limit: 50);
    if (messages.isNotEmpty) {
      state = state.copyWith(messages: messages);
    }
  }

  /// 更新输入框文本
  void updateInput(String text) {
    state = state.copyWith(inputText: text);
  }

  /// 发送消息（普通对话，模板中功能标记为"自由对话"）
  Future<void> sendMessage(String content) async {
    await _send(content, function: '自由对话');
  }

  /// 使用快捷指令发送消息（[function] 填入模板"用户使用的功能"）
  Future<void> sendQuickAction(
    String content,
    String function, {
    String detail = '',
  }) async {
    await _send(content, function: function, detail: detail);
  }

  /// 核心发送逻辑
  Future<void> _send(
    String content, {
    String function = '自由对话',
    String detail = '',
  }) async {
    if (content.trim().isEmpty || state.isLoading) return;

    // 0. 预加载 lingyu-message.md 模板并填充占位符（失败不阻塞发送）
    _activeFunction = function;
    _activeDetail = detail;
    String? systemPrompt;
    try {
      final functionDesc =
          detail.isNotEmpty ? '$function（$detail）' : function;
      final enableThinking = _settingsReader().enableThinking;
      systemPrompt = await MessageTemplate.buildSystemPrompt(
        userContent: content,
        function: functionDesc,
        enableThinking: enableThinking,
      );
    } catch (_) {
      systemPrompt = null;
    }

    // 1. 创建用户消息
    final userMessage = Message(
      id: DateTime.now().millisecondsSinceEpoch.toString(),
      role: MessageRole.user,
      content: content.trim(),
      timestamp: DateTime.now(),
    );

    // 2. 更新 UI：添加用户消息、显示加载状态、清空输入
    state = state.copyWith(
      messages: [...state.messages, userMessage],
      isLoading: true,
      inputText: '',
      error: null,
    );

    // 3. 持久化用户消息
    await _storageService.saveMessage(userMessage);

    // 4. 构建 API 请求的消息数组
    final List<Map<String, String>> requestMessages = [];

    // 系统提示词（lingyu-message.md 模板）放在最前面
    if (systemPrompt != null && systemPrompt.isNotEmpty) {
      requestMessages.add({'role': 'system', 'content': systemPrompt});
    }

    // 按时间顺序添加已有消息（包括刚刚添加的用户消息）
    for (final m in state.messages) {
      requestMessages.add({
        'role': m.role.apiValue,
        'content': m.content,
      });
    }

    // 5. 创建 AI 消息占位（流式填充）
    final aiMessage = Message(
      id: 'ai_${DateTime.now().millisecondsSinceEpoch}',
      role: MessageRole.assistant,
      content: '',
      timestamp: DateTime.now(),
    );
    state = state.copyWith(messages: [...state.messages, aiMessage]);

    // 6. 流式接收 AI 回复
    final buffer = StringBuffer();
    try {
      // 读取最新设置（API Key / 模型 / Base URL 可能已在设置页修改）
      final settings = _settingsReader();
      final stream = _apiService.sendChatStream(
        messages: requestMessages,
        settings: settings,
      );

      await for (final chunk in stream) {
        buffer.write(chunk);
        final text = buffer.toString();

        // 会话可能已被清空（例如用户在 AI 回复中途点了"清除聊天记录"），
        // 此时安全终止本轮，避免在空列表上访问 .last 抛 No element。
        if (state.messages.isEmpty) {
          state = state.copyWith(isLoading: false);
          return;
        }

        // AI 主动触发 Dialog：保存指令前的文本，结束本轮，等待用户确认
        final instruction = findDialogInstruction(text);
        if (instruction != null) {
          final contentBefore = text.substring(0, instruction.start).trim();
          final updatedMessages = state.messages.toList();
          updatedMessages.last = Message(
            id: aiMessage.id,
            role: MessageRole.assistant,
            content: contentBefore,
            timestamp: aiMessage.timestamp,
          );
          state = state.copyWith(messages: updatedMessages);
          await _storageService.saveMessage(updatedMessages.last);
          state = state.copyWith(
            isLoading: false,
            pendingDialog: instruction.pending,
          );
          return;
        }

        // 更新 UI 中的 AI 消息内容
        final updatedMessages = state.messages.toList();
        updatedMessages.last = Message(
          id: aiMessage.id,
          role: MessageRole.assistant,
          content: text,
          timestamp: aiMessage.timestamp,
        );
        state = state.copyWith(messages: updatedMessages);
      }
    } catch (e) {
      // 流异常：更新 AI 消息内容为错误提示
      final updatedMessages = state.messages.toList();
      if (updatedMessages.isEmpty) {
        // 会话已清空：仅结束加载状态，不写错误消息
        state = state.copyWith(isLoading: false);
        return;
      }
      updatedMessages.last = Message(
        id: aiMessage.id,
        role: MessageRole.assistant,
        content: '回复生成失败：$e',
        timestamp: aiMessage.timestamp,
      );
      state = state.copyWith(messages: updatedMessages);
    }

    // 7. 持久化最终的 AI 消息（会话可能已被清空，此时跳过保存）
    final finalAiMessage =
        state.messages.isEmpty ? null : state.messages.last;
    if (finalAiMessage != null) {
      await _storageService.saveMessage(finalAiMessage);
    }

    // 8. 结束加载
    state = state.copyWith(isLoading: false);
  }

  /// 提交用户对 AI 触发弹窗的选择结果，并继续对话
  Future<void> submitDialogResult(DialogResult result) async {
    final pending = state.pendingDialog;
    if (pending == null) return;
    state = state.copyWith(pendingDialog: null);

    final String choiceText;
    if (result.cancelled) {
      choiceText = '【选择】用户取消了本次确认';
    } else if (pending.type == PendingDialogType.options) {
      final selected = result.selectedIndexes
          .map((i) =>
              (i >= 0 && i < pending.options.length) ? pending.options[i] : '')
          .where((s) => s.isNotEmpty)
          .join('、');
      choiceText = '【选择】已选择：${selected.isEmpty ? '无' : selected}'
          '${result.customText.isNotEmpty ? '，补充说明：${result.customText}' : ''}';
    } else {
      choiceText = '【选择】用户${result.agreed == true ? '同意' : '不同意'}'
          '${result.customNote.isNotEmpty ? '，补充说明：${result.customNote}' : ''}';
    }

    // 选择结果作为新消息继续对话（延续功能上下文）
    await _send(choiceText, function: _activeFunction, detail: _activeDetail);
  }

  /// 清空会话（仅清内存，不清持久化）
  void clearCurrentSession() {
    state = state.copyWith(messages: [], inputText: '');
  }

  /// 清空历史记录（内存 + 持久化）
  Future<void> clearHistory() async {
    await _storageService.clearHistory();
    state = state.copyWith(messages: []);
  }
}
