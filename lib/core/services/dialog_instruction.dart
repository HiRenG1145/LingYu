import 'dart:convert';

/// Dialog 类型
enum PendingDialogType { options, agree }

/// AI 通过 `<Dialog .../>` 指令请求的待确认弹窗
class PendingDialog {
  final PendingDialogType type;

  // OptionsDialog 参数
  final List<String> options;
  final bool allowMultiple;
  final int defaultIndex;

  // AgreeDialog 参数
  final String message;
  final bool defaultValue;

  const PendingDialog({
    required this.type,
    this.options = const [],
    this.allowMultiple = false,
    this.defaultIndex = 0,
    this.message = '',
    this.defaultValue = true,
  });
}

/// 用户在 Dialog 中做出的选择结果
class DialogResult {
  final List<int> selectedIndexes;
  final String customText;
  final bool? agreed;
  final String customNote;
  final bool cancelled;

  const DialogResult({
    this.selectedIndexes = const [],
    this.customText = '',
    this.agreed,
    this.customNote = '',
    this.cancelled = false,
  });
}

/// 文本中解析出的 Dialog 指令（含其在原文中的位置）
class DialogInstruction {
  final int start;
  final int end;
  final PendingDialog pending;

  const DialogInstruction({
    required this.start,
    required this.end,
    required this.pending,
  });
}

/// 在回复文本中查找第一个完整的 `<Dialog .../>` 自闭合指令
///
/// 指令未闭合（流式输出中间态）时返回 null，避免误触发。
DialogInstruction? findDialogInstruction(String text) {
  final match = RegExp(
    r'<Dialog\s+([^>]*?)/\s*>',
    caseSensitive: false,
  ).firstMatch(text);
  if (match == null) return null;

  final attrs = _parseAttributes(match.group(1) ?? '');

  // AgreeDialog：含 agree 标记
  if (attrs.containsKey('agree')) {
    return DialogInstruction(
      start: match.start,
      end: match.end,
      pending: PendingDialog(
        type: PendingDialogType.agree,
        message: attrs['message'] ?? '',
        defaultValue: _parseBool(attrs['default'], true),
      ),
    );
  }

  // OptionsDialog：含 options 属性
  if (attrs.containsKey('options')) {
    return DialogInstruction(
      start: match.start,
      end: match.end,
      pending: PendingDialog(
        type: PendingDialogType.options,
        options: _parseOptions(attrs['options']),
        allowMultiple: _parseBool(attrs['allowMultiple'], false),
        defaultIndex: int.tryParse(attrs['defaultIndex'] ?? '') ?? 0,
      ),
    );
  }

  return null;
}

/// 解析 `<Dialog .../>` 属性（支持双引号与单引号）
Map<String, String> _parseAttributes(String raw) {
  final attrs = <String, String>{};
  final doubleQuoted = RegExp(r'(\w+)\s*=\s*"([^"]*)"');
  for (final m in doubleQuoted.allMatches(raw)) {
    attrs[m.group(1)!] = m.group(2)!;
  }
  final singleQuoted = RegExp(r"(\w+)\s*=\s*'([^']*)'");
  for (final m in singleQuoted.allMatches(raw)) {
    attrs[m.group(1)!] = m.group(2)!;
  }
  // 裸标记属性（如 `agree`，无等号与值）
  for (final m in RegExp(r'\b(\w+)\b').allMatches(raw)) {
    attrs.putIfAbsent(m.group(1)!, () => '');
  }
  return attrs;
}

/// 解析 options 属性的 JSON 数组字符串
List<String> _parseOptions(String? raw) {
  if (raw == null || raw.isEmpty) return const [];
  try {
    final decoded = jsonDecode(raw);
    if (decoded is List) {
      return decoded.map((e) => e.toString()).toList();
    }
  } catch (_) {
    // 解析失败返回空列表
  }
  return const [];
}

bool _parseBool(String? raw, bool fallback) {
  if (raw == null) return fallback;
  if (raw == 'true' || raw == '1') return true;
  if (raw == 'false' || raw == '0') return false;
  return fallback;
}
