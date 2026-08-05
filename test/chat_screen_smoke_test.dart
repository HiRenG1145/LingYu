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

/// 不依赖真实 Hive 的存储替身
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
  testWidgets('ChatScreen 可正常构建（含空状态与输入区）', (tester) async {
    final storage = _FakeStorage();

    final container = ProviderContainer(
      overrides: [
        storageServiceProvider.overrideWithValue(storage),
        apiServiceProvider.overrideWithValue(ApiService()),
        settingsProvider.overrideWith(
          (ref) => SettingsProvider(storageService: storage),
        ),
        chatProvider.overrideWith(
          (ref) => ChatProvider(
            apiService: ApiService(),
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

    expect(find.text('开始聊天吧'), findsOneWidget);
    expect(find.text('输入消息...'), findsOneWidget);
  });

  testWidgets('有 AI 消息时（含思考块与复制标记）可正常构建', (tester) async {
    final storage = _FakeStorage();

    final container = ProviderContainer(
      overrides: [
        storageServiceProvider.overrideWithValue(storage),
        apiServiceProvider.overrideWithValue(ApiService()),
        settingsProvider.overrideWith(
          (ref) => SettingsProvider(storageService: storage),
        ),
        chatProvider.overrideWith(
          (ref) => ChatProvider(
            apiService: ApiService(),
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

    // 注入一条带思考块和 <Start>/<End> 的 AI 消息
    container.read(chatProvider.notifier).state = ChatState(
      messages: [
        Message(
          id: 'ai-1',
          role: MessageRole.assistant,
          content: '<Thinking>先分析需求。</Thinking>\n<Start>最终结果。</End>',
          timestamp: DateTime.fromMillisecondsSinceEpoch(1700000000000),
        ),
      ],
    );
    await tester.pumpAndSettle();

    expect(find.text('思考过程'), findsOneWidget);
    expect(find.textContaining('最终结果'), findsOneWidget);
  });
}
