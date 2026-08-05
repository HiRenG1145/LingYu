import 'package:flutter_test/flutter_test.dart';
import 'package:lingyu/core/models/message.dart';
import 'package:lingyu/core/models/settings.dart';

void main() {
  group('Message 模型', () {
    test('JSON 序列化 / 反序列化往返一致', () {
      final message = Message(
        id: 'm1',
        role: MessageRole.assistant,
        content: '你好，灵羽！',
        timestamp: DateTime.fromMillisecondsSinceEpoch(1700000000000),
      );

      final restored = Message.fromJson(message.toJson());

      expect(restored.id, 'm1');
      expect(restored.role, MessageRole.assistant);
      expect(restored.content, '你好，灵羽！');
      expect(restored.timestamp, message.timestamp);
      expect(restored.isAssistant, isTrue);
      expect(restored.isUser, isFalse);
    });

    test('角色 API 字符串转换', () {
      expect(MessageRole.user.apiValue, 'user');
      expect(MessageRole.assistant.apiValue, 'assistant');
      expect(MessageRole.fromApi('assistant'), MessageRole.assistant);
      expect(MessageRole.fromApi('unknown-role'), MessageRole.user);
    });
  });

  group('Settings 模型', () {
    test('默认值符合规格', () {
      final settings = Settings();
      expect(settings.apiKey, isEmpty);
      expect(settings.model, 'deepseek-v4-flash');
      expect(settings.baseUrl, 'https://api.deepseek.com/anthropic');
      expect(settings.themeMode, 'system');
      expect(settings.enableThinking, isTrue);
      expect(settings.useCustomFont, isFalse);
      expect(settings.enableFocusBlur, isTrue);
    });

    test('JSON 序列化 / 反序列化往返一致', () {
      final settings = Settings(
        apiKey: 'sk-test',
        model: 'deepseek-v4-flash',
        baseUrl: 'https://example.com/v1',
        themeMode: 'dark',
        enableThinking: false,
        useCustomFont: true,
        enableFocusBlur: false,
      );

      final restored = Settings.fromJson(settings.toJson());

      expect(restored.apiKey, 'sk-test');
      expect(restored.model, 'deepseek-v4-flash');
      expect(restored.baseUrl, 'https://example.com/v1');
      expect(restored.themeMode, 'dark');
      expect(restored.enableThinking, isFalse);
      expect(restored.useCustomFont, isTrue);
      expect(restored.enableFocusBlur, isFalse);
    });

    test('copyWith 只更新指定字段', () {
      final settings = Settings(apiKey: 'old-key');
      final updated = settings.copyWith(model: 'claude-3.5-sonnet', themeMode: 'light');
      expect(updated.apiKey, 'old-key');
      expect(updated.model, 'claude-3.5-sonnet');
      expect(updated.baseUrl, settings.baseUrl);
      expect(updated.themeMode, 'light');
      expect(settings.themeMode, 'system');
      expect(settings.enableThinking, isTrue);
      expect(settings.useCustomFont, isFalse);
      expect(settings.enableFocusBlur, isTrue);
      final updated2 = settings.copyWith(enableFocusBlur: false);
      expect(updated2.enableFocusBlur, isFalse);
    });
  });
}
