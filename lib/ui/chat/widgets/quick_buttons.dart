import 'package:flutter/material.dart';
import '../../../utils/constants.dart';

/// 快捷指令数据模型
class QuickAction {
  final String label;
  final IconData icon;

  /// 功能名（填入 lingyu-message.md 模板的"用户使用的功能"）
  final String function;

  /// 点击后弹出 OptionsDialog 的预设选项
  final List<String> dialogOptions;

  const QuickAction({
    required this.label,
    required this.icon,
    required this.function,
    required this.dialogOptions,
  });
}

/// 预设的快捷指令列表
const List<QuickAction> defaultQuickActions = [
  QuickAction(
    label: '润色',
    icon: Icons.auto_awesome_rounded,
    function: '润色',
    dialogOptions: ['更正式', '更生动', '更简洁', '保持原样'],
  ),
  QuickAction(
    label: '总结',
    icon: Icons.summarize_rounded,
    function: '总结',
    dialogOptions: ['一句话概括', '100 字以内', '200 字以内', '分点列出'],
  ),
  QuickAction(
    label: '翻译',
    icon: Icons.translate_rounded,
    function: '翻译',
    dialogOptions: ['英语', '日语', '西班牙语'],
  ),
  QuickAction(
    label: '续写',
    icon: Icons.edit_note_rounded,
    function: '续写',
    dialogOptions: ['续写 200 字', '续写 500 字', '继续写一个结局', '补充背景细节'],
  ),
];

/// 快捷指令按钮栏
///
/// 在输入框上方横向排列 4 个圆角按钮。
/// 点击任一按钮，将对应系统提示词 + 输入框内容发送给 AI。
class QuickButtons extends StatelessWidget {
  final List<QuickAction> actions;
  final bool isEnabled;
  final void Function(QuickAction action) onAction;

  const QuickButtons({
    super.key,
    this.actions = defaultQuickActions,
    required this.isEnabled,
    required this.onAction,
  });

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
      child: Row(
        children: actions.map((action) {
          return Expanded(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 4),
              child: Material(
                color: isEnabled
                    ? colorScheme.surfaceContainerLow
                    : colorScheme.surfaceContainerLow.withValues(alpha: 0.5),
                borderRadius: BorderRadius.circular(AppDimens.radius),
                child: InkWell(
                  onTap: isEnabled ? () => onAction(action) : null,
                  borderRadius: BorderRadius.circular(AppDimens.radius),
                  child: Container(
                    padding: const EdgeInsets.symmetric(vertical: 10),
                    decoration: BoxDecoration(
                      border: Border.all(
                        color: colorScheme.outlineVariant,
                        width: 1,
                      ),
                      borderRadius: BorderRadius.circular(AppDimens.radius),
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(
                          action.icon,
                          size: 18,
                          color: colorScheme.primary,
                        ),
                        const SizedBox(width: 6),
                        Text(
                          action.label,
                          style: TextStyle(
                            fontSize: AppDimens.fontSizeHint,
                            color: colorScheme.onSurfaceVariant,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          );
        }).toList(),
      ),
    );
  }
}
