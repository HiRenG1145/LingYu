/// AI 回复内容解析结果
class AiContent {
  /// 思考过程（`<Thinking>` 标签内的内容），无则为 null
  final String? thinking;

  /// 最终文本（`<Start>` 与 `<End>` 之间的内容）
  ///
  /// 若回复中没有复制标记，则回退为去掉思考块后的完整内容。
  final String finalText;

  /// 回复中是否包含 `<Start>` / `<End>` 复制标记
  final bool hasCopyMarkers;

  const AiContent({
    this.thinking,
    required this.finalText,
    required this.hasCopyMarkers,
  });
}

/// 解析 AI 回复：
/// - 提取 `<Thinking>...</Thinking>` 思考过程
/// - 提取 `<Start>...</End>` 要复制给用户的最终文本
///
/// 标签大小写不敏感。流式输出中间态（标签未闭合）也会被处理：
/// 所有标签都不会出现在应用内显示文本中。
AiContent parseAiContent(String raw) {
  final content = raw.trim();
  if (content.isEmpty) {
    return const AiContent(finalText: '', hasCopyMarkers: false);
  }

  // 1. 提取思考过程：优先闭合块，其次未闭合（流式中间态）
  final thinkingMatch = RegExp(
    r'<Thinking\s*>([\s\S]*?)</Thinking\s*>',
    caseSensitive: false,
  ).firstMatch(content);
  final openThinkingMatch = RegExp(
    r'<Thinking\s*>([\s\S]*)$',
    caseSensitive: false,
  ).firstMatch(content);
  final thinking = thinkingMatch != null
      ? thinkingMatch.group(1)?.trim()
      : openThinkingMatch?.group(1)?.trim();

  // 2. 提取 <Start>...</End> 最终文本
  //    闭合标签兼容 `</End>` 与 `<End>` 两种写法
  final startMatch = RegExp(
    r'<Start\s*>([\s\S]*?)</?\s*End\s*>',
    caseSensitive: false,
  ).firstMatch(content);

  String finalText;
  bool hasCopyMarkers;
  if (startMatch != null) {
    finalText = startMatch.group(1)!.trim();
    hasCopyMarkers = true;
  } else {
    // 无闭合复制标记：处理未闭合 <Start>（流式中），并剥离所有标签
    final openStartMatch = RegExp(
      r'<Start\s*>([\s\S]*)$',
      caseSensitive: false,
    ).firstMatch(content);
    if (openStartMatch != null) {
      finalText = _stripTags(openStartMatch.group(1)!);
    } else {
      // 回退为去掉思考块后的内容（闭合思考块移除；未闭合则截到 <Thinking> 前）
      final base = thinkingMatch != null
          ? content.replaceRange(thinkingMatch.start, thinkingMatch.end, '')
          : openThinkingMatch != null
              ? content.substring(0, openThinkingMatch.start)
              : content;
      finalText = _stripTags(base);
    }
    hasCopyMarkers = false;
  }

  return AiContent(
    thinking: (thinking == null || thinking.isEmpty) ? null : thinking,
    finalText: finalText,
    hasCopyMarkers: hasCopyMarkers,
  );
}

/// 剥离所有协议标签（无论是否闭合），保证应用内不显示标签文本
String _stripTags(String text) {
  return text
      .replaceAll(RegExp(r'</?Start\s*>', caseSensitive: false), '')
      .replaceAll(RegExp(r'</?End\s*>', caseSensitive: false), '')
      .replaceAll(RegExp(r'</?Thinking\s*>', caseSensitive: false), '')
      .trim();
}
