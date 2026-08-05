import 'package:flutter/material.dart';
import '../../../utils/constants.dart' show AppDimens;

/// OptionsDialog 的返回结果
class OptionsDialogResult {
  /// 用户选择的预设选项索引（多选时为多个元素）
  final List<int> selectedIndexes;

  /// 用户手动输入的自定义文本（无则为空字符串）
  final String customText;

  const OptionsDialogResult({
    required this.selectedIndexes,
    this.customText = '',
  });
}

/// 弹出 OptionsDialog：提供预设选项 + 允许自定义输入
///
/// 对应 lingyu-message.md 中的 OptionsDialog 组件说明。
Future<OptionsDialogResult?> showOptionsDialog(
  BuildContext context, {
  required List<String> options,
  int defaultIndex = 0,
  bool allowMultiple = false,
  bool allowCustomInput = true,
}) {
  return showDialog<OptionsDialogResult>(
    context: context,
    builder: (_) => _OptionsDialog(
      options: options,
      defaultIndex: defaultIndex,
      allowMultiple: allowMultiple,
      allowCustomInput: allowCustomInput,
    ),
  );
}

class _OptionsDialog extends StatefulWidget {
  final List<String> options;
  final int defaultIndex;
  final bool allowMultiple;
  final bool allowCustomInput;

  const _OptionsDialog({
    required this.options,
    required this.defaultIndex,
    required this.allowMultiple,
    required this.allowCustomInput,
  });

  @override
  State<_OptionsDialog> createState() => _OptionsDialogState();
}

class _OptionsDialogState extends State<_OptionsDialog> {
  late int? _selectedSingle;
  late final Set<int> _selectedMultiple;
  late final TextEditingController _customController;

  @override
  void initState() {
    super.initState();
    final validDefault = widget.defaultIndex >= 0 &&
        widget.defaultIndex < widget.options.length;
    _selectedSingle = widget.allowMultiple
        ? null
        : (validDefault ? widget.defaultIndex : 0);
    _selectedMultiple = <int>{
      if (widget.allowMultiple && validDefault) widget.defaultIndex,
    };
    _customController = TextEditingController();
  }

  @override
  void dispose() {
    _customController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;

    return AlertDialog(
      title: const Text('请确认'),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              widget.allowMultiple ? '可多选，或直接输入你的想法' : '请选择一个选项',
              style: TextStyle(
                fontSize: AppDimens.fontSizeHint,
                color: colorScheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: 8),
            // 预设选项
            if (widget.allowMultiple)
              ...List.generate(widget.options.length, (index) {
                final option = widget.options[index];
                return CheckboxListTile(
                  value: _selectedMultiple.contains(index),
                  onChanged: (checked) {
                    setState(() {
                      if (checked == true) {
                        _selectedMultiple.add(index);
                      } else {
                        _selectedMultiple.remove(index);
                      }
                    });
                  },
                  title: Text(option),
                  dense: true,
                  controlAffinity: ListTileControlAffinity.leading,
                );
              })
            else
              RadioGroup<int>(
                groupValue: _selectedSingle,
                onChanged: (value) =>
                    setState(() => _selectedSingle = value),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: List.generate(widget.options.length, (index) {
                    final option = widget.options[index];
                    return RadioListTile<int>(
                      value: index,
                      title: Text(option),
                      dense: true,
                      controlAffinity: ListTileControlAffinity.leading,
                    );
                  }),
                ),
              ),
            // 自定义输入
            if (widget.allowCustomInput) ...[
              const SizedBox(height: 8),
              TextField(
                controller: _customController,
                maxLines: 2,
                decoration: const InputDecoration(
                  hintText: '也可以直接输入你的要求，例如：法语 / 更口语化…',
                ),
              ),
            ],
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('取消'),
        ),
        FilledButton(
          onPressed: () {
            final selected = widget.allowMultiple
                ? (_selectedMultiple.toList()..sort())
                : [_selectedSingle ?? 0];
            Navigator.pop(
              context,
              OptionsDialogResult(
                selectedIndexes: selected,
                customText: _customController.text.trim(),
              ),
            );
          },
          child: const Text('确定'),
        ),
      ],
    );
  }
}

/// AgreeDialog 的返回结果
class AgreeDialogResult {
  /// 用户是否同意
  final bool agreed;

  /// 用户手动输入的补充说明（无则为空字符串）
  final String customNote;

  const AgreeDialogResult({required this.agreed, this.customNote = ''});
}

/// 弹出 AgreeDialog：询问用户是否同意 + 允许补充说明
///
/// 对应 lingyu-message.md 中的 AgreeDialog 组件说明。
Future<AgreeDialogResult?> showAgreeDialog(
  BuildContext context, {
  required String message,
  bool allowCustomInput = true,
}) {
  return showDialog<AgreeDialogResult>(
    context: context,
    builder: (_) => _AgreeDialog(
      message: message,
      allowCustomInput: allowCustomInput,
    ),
  );
}

class _AgreeDialog extends StatefulWidget {
  final String message;
  final bool allowCustomInput;

  const _AgreeDialog({
    required this.message,
    required this.allowCustomInput,
  });

  @override
  State<_AgreeDialog> createState() => _AgreeDialogState();
}

class _AgreeDialogState extends State<_AgreeDialog> {
  late final TextEditingController _noteController;

  @override
  void initState() {
    super.initState();
    _noteController = TextEditingController();
  }

  @override
  void dispose() {
    _noteController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('请确认'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(widget.message),
          if (widget.allowCustomInput) ...[
            const SizedBox(height: 8),
            TextField(
              controller: _noteController,
              maxLines: 2,
              decoration: const InputDecoration(
                hintText: '补充说明（可选），例如：只复制总结部分…',
              ),
            ),
          ],
        ],
      ),
      actions: [
        TextButton(
          onPressed: () {
            Navigator.pop(
              context,
              AgreeDialogResult(
                agreed: false,
                customNote: _noteController.text.trim(),
              ),
            );
          },
          child: const Text('不同意'),
        ),
        FilledButton(
          onPressed: () {
            Navigator.pop(
              context,
              AgreeDialogResult(
                agreed: true,
                customNote: _noteController.text.trim(),
              ),
            );
          },
          child: const Text('同意'),
        ),
      ],
    );
  }
}
