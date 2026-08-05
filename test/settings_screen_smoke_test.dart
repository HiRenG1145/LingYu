import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lingyu/core/models/message.dart';
import 'package:lingyu/core/models/settings.dart';
import 'package:lingyu/core/providers/chat_provider.dart';
import 'package:lingyu/core/providers/settings_provider.dart';
import 'package:lingyu/core/services/api_service.dart';
import 'package:lingyu/core/services/storage_service.dart';
import 'package:lingyu/ui/settings/settings_screen.dart';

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
  testWidgets('设置页可构建，切换主题与"启用思考"开关不崩溃', (tester) async {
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
        child: const MaterialApp(home: SettingsScreen()),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('设置'), findsOneWidget);

    // 切换主题分段按钮
    await tester.tap(find.text('深色'));
    await tester.pumpAndSettle();
    expect(container.read(settingsProvider).themeMode, 'dark');

    // 切换"启用思考"开关
    final thinkingSwitch = find.widgetWithText(SwitchListTile, '启用思考');
    await tester.ensureVisible(thinkingSwitch);
    await tester.pumpAndSettle();
    await tester.tap(thinkingSwitch);
    await tester.pumpAndSettle();
    expect(container.read(settingsProvider).enableThinking, isFalse);

    // 切换"自定义字体"开关
    final fontSwitch = find.widgetWithText(SwitchListTile, '自定义字体');
    await tester.ensureVisible(fontSwitch);
    await tester.pumpAndSettle();
    await tester.tap(fontSwitch);
    await tester.pumpAndSettle();
    expect(container.read(settingsProvider).useCustomFont, isTrue);

    // 切换"聚焦模糊"开关
    final focusSwitch = find.widgetWithText(SwitchListTile, '聚焦模糊');
    await tester.ensureVisible(focusSwitch);
    await tester.pumpAndSettle();
    await tester.tap(focusSwitch);
    await tester.pumpAndSettle();
    expect(container.read(settingsProvider).enableFocusBlur, isFalse);

    // 保存设置
    await tester.tap(find.text('保存设置'));
    await tester.pumpAndSettle();

    // 保存后设置已写入（SnackBar 有时序限制，这里验证状态）
    final saved = container.read(settingsProvider);
    expect(saved.themeMode, 'dark');
    expect(saved.enableThinking, isFalse);
  });
}
