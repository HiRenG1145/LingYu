import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lingyu/core/models/message.dart';
import 'package:lingyu/core/models/settings.dart';
import 'package:lingyu/core/providers/chat_provider.dart';
import 'package:lingyu/core/providers/settings_provider.dart';
import 'package:lingyu/core/services/api_service.dart';
import 'package:lingyu/core/services/storage_service.dart';

/// 可手动控制流节奏的假 API
class _StreamApi extends ApiService {
  final StreamController<String> controller = StreamController<String>();

  @override
  Stream<String> sendChatStream({
    required List<Map<String, String>> messages,
    required Settings settings,
  }) {
    return controller.stream;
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
  test('AI 流式回复中途清空会话不崩溃（回归：Bad state: No element）', () async {
    TestWidgetsFlutterBinding.ensureInitialized();

    final storage = _FakeStorage();
    final api = _StreamApi();
    final container = ProviderContainer(
      overrides: [
        storageServiceProvider.overrideWithValue(storage),
        apiServiceProvider.overrideWithValue(api),
        settingsProvider.overrideWith(
          (ref) => SettingsProvider(storageService: storage),
        ),
        chatProvider.overrideWith(
          (ref) => ChatProvider(
            apiService: api,
            storageService: storage,
            settingsReader: () => ref.read(settingsProvider),
          ),
        ),
      ],
    );
    addTearDown(container.dispose);

    final chat = container.read(chatProvider.notifier);

    // 1. 发送消息（不等待完成，让流停留在"进行中"）
    final sending = chat.sendMessage('你好');

    // 2. 等待流开始（isLoading 置为 true 且已订阅流）
    var attempts = 0;
    while (!container.read(chatProvider).isLoading && attempts < 200) {
      await Future<void>.delayed(const Duration(milliseconds: 10));
      attempts++;
    }
    expect(container.read(chatProvider).isLoading, isTrue);

    // 3. AI 回复第一段
    api.controller.add('第一段回复');
    await Future<void>.delayed(const Duration(milliseconds: 30));

    // 4. 用户中途清空聊天记录
    await chat.clearHistory();
    expect(container.read(chatProvider).messages, isEmpty);

    // 5. AI 继续输出 → 旧代码会在空列表上访问 .last 抛异常
    api.controller.add('第二段回复');
    await api.controller.close();

    // 6. 发送流程应正常结束，不抛 StateError
    await sending;

    final state = container.read(chatProvider);
    expect(state.messages, isEmpty);
    expect(state.isLoading, isFalse);
  });
}
