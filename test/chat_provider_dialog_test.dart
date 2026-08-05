import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lingyu/core/models/message.dart';
import 'package:lingyu/core/models/settings.dart';
import 'package:lingyu/core/providers/chat_provider.dart';
import 'package:lingyu/core/providers/settings_provider.dart';
import 'package:lingyu/core/services/ai_content_parser.dart';
import 'package:lingyu/core/services/api_service.dart';
import 'package:lingyu/core/services/dialog_instruction.dart';
import 'package:lingyu/core/services/storage_service.dart';

/// 第一轮返回 AI 触发的 OptionsDialog 指令，第二轮返回最终结果
class _TwoRoundApi extends ApiService {
  int _callCount = 0;

  @override
  Stream<String> sendChatStream({
    required List<Map<String, String>> messages,
    required Settings settings,
  }) async* {
    _callCount++;
    if (_callCount == 1) {
      yield '<Thinking>需要确认目标语言。</Thinking>\n';
      yield '<Dialog options=\'["英语","日语"]\' defaultIndex="0"/>';
    } else {
      yield '<Start>Hello, world!</End>';
    }
  }
}

class _FakeStorage extends StorageService {
  @override
  Settings loadSettings() => Settings();

  @override
  List<Message> loadMessages({int limit = 50}) => [];

  @override
  Future<void> saveMessage(Message message) async {}

  @override
  Future<void> saveSettings(Settings settings) async {}

  @override
  Future<void> clearHistory() async {}
}

void main() {
  test('AI 触发 OptionsDialog：暂停回复 → 提交选择 → 继续对话', () async {
    final storage = _FakeStorage();
    final container = ProviderContainer(
      overrides: [
        storageServiceProvider.overrideWithValue(storage),
        apiServiceProvider.overrideWithValue(_TwoRoundApi()),
        settingsProvider.overrideWith(
          (ref) => SettingsProvider(storageService: storage),
        ),
        chatProvider.overrideWith(
          (ref) => ChatProvider(
            apiService: _TwoRoundApi(),
            storageService: storage,
            settingsReader: () => ref.read(settingsProvider),
          ),
        ),
      ],
    );
    addTearDown(container.dispose);

    // 第一轮：AI 回复中含 Dialog 指令
    await container
        .read(chatProvider.notifier)
        .sendMessage('帮我翻译这段话');

    var state = container.read(chatProvider);
    expect(state.isLoading, isFalse);
    expect(state.pendingDialog, isNotNull);
    expect(state.pendingDialog!.type, PendingDialogType.options);
    expect(state.pendingDialog!.options, ['英语', '日语']);

    // AI 消息中不残留 Dialog 指令
    final firstAi = state.messages.last;
    expect(firstAi.isAssistant, isTrue);
    expect(firstAi.content, isNot(contains('<Dialog')));
    expect(firstAi.content, contains('需要确认目标语言'));

    // 提交选择（选"日语"）
    await container
        .read(chatProvider.notifier)
        .submitDialogResult(const DialogResult(selectedIndexes: [1]));

    state = container.read(chatProvider);
    expect(state.pendingDialog, isNull);
    expect(state.isLoading, isFalse);

    // 第二轮完成，最终消息为 AI 结果
    final last = state.messages.last;
    expect(last.isAssistant, isTrue);
    expect(parseAiContent(last.content).finalText, 'Hello, world!');

    // 用户选择消息已进入会话
    final userChoice = state.messages
        .where((m) => m.isUser)
        .last;
    expect(userChoice.content, contains('日语'));
  });
}
