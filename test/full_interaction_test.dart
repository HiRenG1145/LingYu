import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lingyu/core/models/message.dart';
import 'package:lingyu/core/models/settings.dart';
import 'package:lingyu/core/providers/chat_provider.dart';
import 'package:lingyu/core/providers/settings_provider.dart';
import 'package:lingyu/core/services/api_service.dart';
import 'package:lingyu/core/services/dialog_instruction.dart';
import 'package:lingyu/core/services/storage_service.dart';
import 'package:lingyu/ui/chat/chat_screen.dart';

/// 第一轮触发 OptionsDialog，第二轮返回最终结果
class _FakeApi extends ApiService {
  int _callCount = 0;

  @override
  Stream<String> sendChatStream({
    required List<Map<String, String>> messages,
    required Settings settings,
  }) async* {
    _callCount++;
    if (_callCount == 1) {
      yield '需要确认翻译语言。\n';
      yield '<Dialog options=\'["英语","日语"]\' defaultIndex="0"/>';
    } else {
      yield '<Start>Hello!</End>';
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
  testWidgets('设置交互 + 发送 + AI 弹窗 + 选择回传 全链路', (tester) async {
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

    // 1. 进入设置页
    await tester.tap(find.byIcon(Icons.settings_rounded));
    await tester.pumpAndSettle();

    // 2. 切换主题：深色
    await tester.tap(find.text('深色'));
    await tester.pumpAndSettle();
    expect(container.read(settingsProvider).themeMode, 'dark');

    // 3. 拨"启用思考"开关
    final thinkingSwitch = find.widgetWithText(SwitchListTile, '启用思考');
    await tester.ensureVisible(thinkingSwitch);
    await tester.pumpAndSettle();
    await tester.tap(thinkingSwitch);
    await tester.pumpAndSettle();
    expect(container.read(settingsProvider).enableThinking, isFalse);

    // 4. 拨"自定义字体"开关
    final fontSwitch = find.widgetWithText(SwitchListTile, '自定义字体');
    await tester.ensureVisible(fontSwitch);
    await tester.pumpAndSettle();
    await tester.tap(fontSwitch);
    await tester.pumpAndSettle();
    expect(container.read(settingsProvider).useCustomFont, isTrue);

    // 5. 保存设置
    await tester.ensureVisible(find.text('保存设置'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('保存设置'));
    await tester.pumpAndSettle();

    // 6. 返回聊天页
    await tester.tap(find.byType(BackButton));
    await tester.pumpAndSettle();

    // 7. 输入并发送（普通消息 → AI 第一轮触发弹窗）
    await tester.enterText(find.byType(TextField), '帮我翻译这段话');
    await tester.pump();
    await tester.testTextInput.receiveAction(TextInputAction.send);
    await tester.pumpAndSettle();

    // 8. AI 触发的 OptionsDialog 弹出
    expect(find.textContaining('请确认'), findsWidgets);
    final state1 = container.read(chatProvider);
    expect(state1.pendingDialog, isNotNull);
    expect(state1.pendingDialog!.type, PendingDialogType.options);

    // 9. 选择"日语"并确定
    await tester.tap(find.text('日语'));
    await tester.pump();
    await tester.tap(find.text('确定'));
    await tester.pumpAndSettle();

    // 10. 第二轮完成
    final state2 = container.read(chatProvider);
    expect(state2.pendingDialog, isNull);
    final last = state2.messages.last;
    expect(last.isAssistant, isTrue);
    expect(last.content, contains('Hello!'));
  });
}
