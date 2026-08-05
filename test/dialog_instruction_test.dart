import 'package:flutter_test/flutter_test.dart';
import 'package:lingyu/core/services/dialog_instruction.dart';

void main() {
  group('findDialogInstruction', () {
    test('解析 OptionsDialog 指令', () {
      const text = '请选择风格\n<Dialog options=\'["更正式","更生动"]\' allowMultiple="false" defaultIndex="1"/>';

      final instruction = findDialogInstruction(text);

      expect(instruction, isNotNull);
      expect(instruction!.pending.type, PendingDialogType.options);
      expect(instruction.pending.options, ['更正式', '更生动']);
      expect(instruction.pending.allowMultiple, isFalse);
      expect(instruction.pending.defaultIndex, 1);
      // 指令位置正确（可用于截取指令前的文本）
      expect(text.substring(0, instruction.start).trim(), '请选择风格');
    });

    test('解析 AgreeDialog 指令', () {
      const text =
          '<Dialog agree message="是否继续？" default="false"/>';

      final instruction = findDialogInstruction(text);

      expect(instruction, isNotNull);
      expect(instruction!.pending.type, PendingDialogType.agree);
      expect(instruction.pending.message, '是否继续？');
      expect(instruction.pending.defaultValue, isFalse);
    });

    test('指令未闭合（流式中间态）时不触发', () {
      const text = '<Dialog options=\'["更正式","更生动"]\'';

      expect(findDialogInstruction(text), isNull);
    });

    test('无指令时返回 null', () {
      const text = '普通回复内容。';

      expect(findDialogInstruction(text), isNull);
    });
  });
}
