import 'package:flutter/services.dart';

/// 灵羽消息模板（lingyu-message.md）加载与填充
///
/// 每次发送请求前，将 `lingyu-message.md` 作为系统提示词，
/// 并把模板中的两个占位小节替换为实际内容：
/// - `# 用户发送的信息` → 本次用户输入
/// - `# 用户使用的功能` → 本次使用的功能（如"润色（风格：更正式）"）
class MessageTemplate {
  MessageTemplate._();

  /// 模板资源路径（在 pubspec.yaml 中声明）
  static const String _assetPath = 'lingyu-message.md';

  /// 构建发送用的系统提示词
  ///
  /// [userContent] 用户输入原文；[function] 功能描述（可为空表示自由对话）。
  /// [enableThinking] 是否要求 AI 输出思考过程（`<Thinking>` 块）。
  static Future<String> buildSystemPrompt({
    required String userContent,
    String function = '自由对话',
    bool enableThinking = true,
  }) async {
    // 从打包资源读取模板（用户修改 md 后重新构建即生效）
    final template = await rootBundle.loadString(_assetPath);
    final withUserContent = _fillSection(
      template,
      '用户发送的信息',
      userContent.trim(),
    );
    final filled = _fillSection(
      withUserContent,
      '用户使用的功能',
      function.trim(),
    );

    // 动态追加本次输出要求（跟随设置里的"启用思考"开关）
    final outputRule = enableThinking
        ? '请先用 <Thinking> 展示思考过程，再用 <Start> 与 <End> 包裹最终文本。'
        : '请直接输出最终结果（不要思考过程），并用 <Start> 与 <End> 包裹最终文本。';
    return '$filled\n\n# 本次输出要求\n$outputRule\n';
  }

  /// 将模板中指定小节（标题到下一个 `# ` 标题之间）替换为 [content]
  static String _fillSection(
    String template,
    String sectionTitle,
    String content,
  ) {
    final header = '# $sectionTitle';
    final start = template.indexOf(header);
    if (start == -1) return template;

    final bodyStart = start + header.length;
    final nextHeader = template.indexOf('\n# ', bodyStart);
    final bodyEnd = nextHeader == -1 ? template.length : nextHeader;

    return template.replaceRange(bodyStart, bodyEnd, '\n\n$content\n');
  }
}
