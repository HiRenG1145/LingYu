import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lingyu/core/models/message.dart';
import 'package:lingyu/core/models/settings.dart';
import 'package:lingyu/core/providers/chat_provider.dart';
import 'package:lingyu/core/providers/settings_provider.dart';
import 'package:lingyu/core/services/api_service.dart';
import 'package:lingyu/core/services/storage_service.dart';
import 'package:lingyu/ui/chat/chat_screen.dart';

/// 返回固定流式结果的假 API（验证完整链路不崩溃）
class _FakeApi extends ApiService {
  @override
  Stream<String> sendChatStream({
    required List<Map<String, String>> messages,
    required Settings settings,
  }) async* {
    yield '<Thinking>先分析需求。</Thinking>';
    yield '<Start>这是最终结果。</End>';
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
  testWidgets('输入 → 快捷指令 → 确认 Dialog → 发送 → 复制确认 全流程', (tester) async {
    final storage = _FakeStorage();
    final container = ProviderContainer(
      overrides: [
        storageServiceProvider.overrideWithValue(storage),
        apiServiceProvider.overrideWithValue(_FakeApi()),
        settingsProvider.overrideWith(
          (ref) => SettingsProvider(storageService: storage),
        ),
        chatProvider.overrideWith(
          (ref) => ChatProvider(
            apiService: _FakeApi(),
            storageService: storage,
            settingsReader: () => ref.read(settingsProvider),
          ),
        ),
      ],
    );
    addTearDown(container.dispose);

    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: const MaterialApp(home: ChatScreen()),
      ),
    );
    await tester.pumpAndSettle();

    // 输入文本
    await tester.enterText(find.byType(TextField), '这是一段待润色的文字');
    await tester.pump();

    // 点击"润色"快捷指令
    await tester.tap(find.text('润色'));
    await tester.pumpAndSettle();

    // OptionsDialog 出现，直接点确定（使用默认选项）
    await tester.tap(find.text('确定'));
    await tester.pumpAndSettle();

    // 流式回复完成 → 复制确认 AgreeDialog 出现
    await tester.pumpAndSettle();
    expect(find.textContaining('是否将 AI 回复复制到剪贴板'), findsOneWidget);

    // 点"同意"复制
    await tester.tap(find.text('同意'));
    await tester.pumpAndSettle();

    // Dialog 已关闭，AI 消息保留（复制走系统剪贴板，测试环境不验证 SnackBar）
    expect(find.text('同意'), findsNothing);
    final messages = container.read(chatProvider).messages;
    expect(messages.last.isAssistant, isTrue);
    expect(messages.last.content, contains('最终结果'));
  });
}
