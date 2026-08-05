import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lingyu/ui/chat/widgets/action_dialogs.dart';

void main() {
  testWidgets('OptionsDialog 单选切换 + 自定义输入 + 返回结果', (tester) async {
    OptionsDialogResult? result;

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Builder(
            builder: (context) => Center(
              child: ElevatedButton(
                onPressed: () async {
                  result = await showOptionsDialog(
                    context,
                    options: ['更正式', '更生动', '更简洁'],
                  );
                },
                child: const Text('打开'),
              ),
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.text('打开'));
    await tester.pumpAndSettle();

    // 切换选择第二个预设选项
    await tester.tap(find.text('更生动'));
    await tester.pump();

    // 输入自定义文本
    await tester.enterText(find.byType(TextField), '更口语化');
    await tester.pump();

    await tester.tap(find.text('确定'));
    await tester.pumpAndSettle();

    expect(result, isNotNull);
    expect(result!.selectedIndexes, [1]);
    expect(result!.customText, '更口语化');
  });

  testWidgets('AgreeDialog 点同意 + 补充说明', (tester) async {
    AgreeDialogResult? result;

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Builder(
            builder: (context) => Center(
              child: ElevatedButton(
                onPressed: () async {
                  result = await showAgreeDialog(
                    context,
                    message: '是否继续？',
                  );
                },
                child: const Text('打开'),
              ),
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.text('打开'));
    await tester.pumpAndSettle();

    // 输入补充说明，点"同意"
    await tester.enterText(find.byType(TextField), '请缩短到 100 字');
    await tester.pump();

    await tester.tap(find.text('同意'));
    await tester.pumpAndSettle();

    expect(result, isNotNull);
    expect(result!.agreed, isTrue);
    expect(result!.customNote, '请缩短到 100 字');
  });

  testWidgets('AgreeDialog 点不同意返回拒绝', (tester) async {
    AgreeDialogResult? result;

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Builder(
            builder: (context) => Center(
              child: ElevatedButton(
                onPressed: () async {
                  result = await showAgreeDialog(
                    context,
                    message: '是否清除记录？',
                    allowCustomInput: false,
                  );
                },
                child: const Text('打开'),
              ),
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.text('打开'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('不同意'));
    await tester.pumpAndSettle();

    expect(result, isNotNull);
    expect(result!.agreed, isFalse);
  });
}
