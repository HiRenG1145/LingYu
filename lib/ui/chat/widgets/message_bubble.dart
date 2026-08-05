import 'package:flutter/material.dart';
import 'package:flutter_markdown/flutter_markdown.dart';
import 'package:highlight/highlight.dart';
import 'package:intl/intl.dart';
import '../../../core/models/message.dart';
import '../../../core/services/ai_content_parser.dart';
import '../../../utils/constants.dart';

/// Markdown 代码块语法高亮器
///
/// 基于 `highlight` 包解析代码，并按 hljs 语义类映射颜色，
/// 配合 flutter_markdown 的 `syntaxHighlighter` 参数使用。
class _HighlightSyntaxHighlighter extends SyntaxHighlighter {
  @override
  TextSpan format(String source) {
    final result = highlight.parse(source);
    final spans = _buildSpans(result.nodes);
    return TextSpan(
      style: _codeBaseStyle,
      children: spans.isEmpty ? [TextSpan(text: source)] : spans,
    );
  }

  /// 递归遍历 highlight 的语法树，生成带颜色的 TextSpan
  List<TextSpan> _buildSpans(List<Node>? nodes) {
    if (nodes == null || nodes.isEmpty) return const [];

    final spans = <TextSpan>[];
    for (final node in nodes) {
      if (node.value != null) {
        // 文本节点
        spans.add(
          TextSpan(text: node.value, style: _styleFor(node.className)),
        );
      } else if (node.children != null) {
        // 元素节点：递归子节点
        spans.addAll(_buildSpans(node.children));
      }
    }
    return spans;
  }

  /// 根据 hljs 类名映射颜色（类名已由 highlight 包去除前缀）
  TextStyle? _styleFor(String? className) {
    if (className == null) return null;
    switch (className) {
      case 'comment':
      case 'quote':
        return const TextStyle(
          color: Color(0xFF6B7280),
          fontStyle: FontStyle.italic,
        );
      case 'keyword':
      case 'selector-tag':
      case 'literal':
      case 'section':
      case 'link':
        return const TextStyle(color: Color(0xFFC678DD));
      case 'string':
      case 'regexp':
      case 'addition':
        return const TextStyle(color: Color(0xFF98C379));
      case 'number':
      case 'symbol':
      case 'bullet':
        return const TextStyle(color: Color(0xFFE5C07B));
      case 'title':
      case 'name':
      case 'built_in':
      case 'attr':
      case 'attribute':
        return const TextStyle(color: Color(0xFF61AFEF));
      case 'type':
      case 'class':
        return const TextStyle(color: Color(0xFF56B6C2));
      default:
        return null;
    }
  }
}

/// 代码块基础样式（等宽字体）
const TextStyle _codeBaseStyle = TextStyle(
  fontSize: 14,
  height: 1.4,
  fontFamily: 'monospace',
  color: Color(0xFFE6E6E6),
);

/// 消息气泡组件
///
/// 用户消息靠右（蓝色背景），AI 消息靠左（灰色背景）。
/// AI 消息支持 Markdown 渲染（代码高亮、表格、列表），消息出现时带淡入动画。
class MessageBubble extends StatefulWidget {
  final Message message;

  /// 是否显示 AI 的思考过程（<Thinking> 块）
  final bool showThinking;

  const MessageBubble({
    super.key,
    required this.message,
    this.showThinking = true,
  });

  @override
  State<MessageBubble> createState() => _MessageBubbleState();
}

class _MessageBubbleState extends State<MessageBubble>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  late final Animation<double> _fadeAnimation;

  @override
  void initState() {
    super.initState();
    // 淡入动画，时长 200ms
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 200),
    );
    _fadeAnimation = CurvedAnimation(
      parent: _controller,
      curve: Curves.easeIn,
    );
    _controller.forward();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isUser = widget.message.isUser;
    final colorScheme = Theme.of(context).colorScheme;
    final parsed = parseAiContent(widget.message.content);

    return FadeTransition(
      opacity: _fadeAnimation,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 6),
        child: Row(
          mainAxisAlignment:
              isUser ? MainAxisAlignment.end : MainAxisAlignment.start,
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            // 气泡
            Flexible(
              child: Container(
                constraints: BoxConstraints(
                  maxWidth: MediaQuery.of(context).size.width * 0.75,
                ),
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 10,
                ),
                decoration: BoxDecoration(
                  color: isUser
                      ? colorScheme.primary
                      : colorScheme.surfaceContainerHigh,
                  borderRadius: BorderRadius.only(
                    topLeft: const Radius.circular(AppDimens.radius),
                    topRight: const Radius.circular(AppDimens.radius),
                    bottomLeft: isUser
                        ? const Radius.circular(AppDimens.radius)
                        : const Radius.circular(4),
                    bottomRight: isUser
                        ? const Radius.circular(4)
                        : const Radius.circular(AppDimens.radius),
                  ),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // 消息内容：用户消息纯文本，AI 消息渲染 Markdown
                    if (isUser)
                      SelectableText(
                        widget.message.content,
                        style: TextStyle(
                          fontSize: AppDimens.fontSizeContent,
                          color: colorScheme.onPrimary,
                          height: 1.5,
                        ),
                      )
                    else ...[
                      // 思考过程（可选显示）
                      if (widget.showThinking && parsed.thinking != null)
                        _buildThinkingBlock(context, parsed.thinking!),
                      // 最终文本（隐藏 <Start>/<End> 标签）
                      _buildMarkdown(context, parsed.finalText),
                    ],
                    const SizedBox(height: 4),
                    // 时间戳
                    Align(
                      alignment: Alignment.bottomRight,
                      child: Text(
                        _formatTime(widget.message.timestamp),
                        style: TextStyle(
                          fontSize: 11,
                          color: isUser
                              ? colorScheme.onPrimary.withValues(alpha: 0.8)
                              : colorScheme.onSurfaceVariant.withValues(
                                  alpha: 0.8,
                                ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// 格式化时间戳为 HH:mm
  String _formatTime(DateTime time) {
    // 使用 intl 包格式化（技术栈要求）
    return DateFormat('HH:mm').format(time);
  }

  /// 思考过程块（浅色底 + 斜体小字）
  Widget _buildThinkingBlock(BuildContext context, String thinking) {
    final colorScheme = Theme.of(context).colorScheme;
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      decoration: BoxDecoration(
        color: colorScheme.surfaceContainerHighest.withValues(alpha: 0.6),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                Icons.psychology_rounded,
                size: 14,
                color: colorScheme.onSurfaceVariant,
              ),
              const SizedBox(width: 4),
              Text(
                '思考过程',
                style: TextStyle(
                  fontSize: 12,
                  color: colorScheme.onSurfaceVariant,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            thinking,
            style: TextStyle(
              fontSize: 13,
              color: colorScheme.onSurfaceVariant,
              fontStyle: FontStyle.italic,
              height: 1.4,
            ),
          ),
        ],
      ),
    );
  }

  /// AI 消息的 Markdown 渲染
  Widget _buildMarkdown(BuildContext context, String content) {
    final colorScheme = Theme.of(context).colorScheme;

    // 完全显式构造样式表（不依赖 ThemeData.fromTheme，
    // 避免新版 Flutter 默认 TextTheme 字号为 null 时触发断言）
    final styleSheet = MarkdownStyleSheet(
      a: TextStyle(
        color: colorScheme.primary,
        decoration: TextDecoration.underline,
      ),
      p: TextStyle(
        fontSize: AppDimens.fontSizeContent,
        color: colorScheme.onSurface,
        height: 1.5,
      ),
      // 行内代码 / 代码块：深色底 + 等宽字体（语法颜色由 SyntaxHighlighter 提供）
      code: _codeBaseStyle.copyWith(
        backgroundColor: const Color(0xFF111827),
      ),
      codeblockPadding: const EdgeInsets.all(10),
      codeblockDecoration: BoxDecoration(
        color: const Color(0xFF111827),
        borderRadius: BorderRadius.circular(8),
      ),
      h1: TextStyle(
        fontSize: 22,
        fontWeight: FontWeight.bold,
        color: colorScheme.onSurface,
      ),
      h1Padding: const EdgeInsets.only(top: 12, bottom: 4),
      h2: TextStyle(
        fontSize: 20,
        fontWeight: FontWeight.bold,
        color: colorScheme.onSurface,
      ),
      h2Padding: const EdgeInsets.only(top: 10, bottom: 4),
      h3: TextStyle(
        fontSize: 18,
        fontWeight: FontWeight.w600,
        color: colorScheme.onSurface,
      ),
      h3Padding: const EdgeInsets.only(top: 8, bottom: 4),
      h4: TextStyle(
        fontSize: AppDimens.fontSizeContent,
        fontWeight: FontWeight.w600,
        color: colorScheme.onSurface,
      ),
      h4Padding: const EdgeInsets.only(top: 6, bottom: 2),
      h5: TextStyle(
        fontSize: AppDimens.fontSizeContent,
        fontWeight: FontWeight.w500,
        color: colorScheme.onSurface,
      ),
      h5Padding: const EdgeInsets.only(top: 6, bottom: 2),
      h6: TextStyle(
        fontSize: 15,
        fontWeight: FontWeight.w500,
        color: colorScheme.onSurfaceVariant,
      ),
      h6Padding: const EdgeInsets.only(top: 6, bottom: 2),
      em: const TextStyle(fontStyle: FontStyle.italic),
      strong: const TextStyle(fontWeight: FontWeight.bold),
      del: const TextStyle(decoration: TextDecoration.lineThrough),
      blockquote: TextStyle(
        fontSize: AppDimens.fontSizeContent,
        color: colorScheme.onSurfaceVariant,
        height: 1.5,
      ),
      blockquotePadding: const EdgeInsets.only(left: 12),
      blockquoteDecoration: BoxDecoration(
        border: Border(
          left: BorderSide(color: colorScheme.primary, width: 3),
        ),
      ),
      blockSpacing: 8,
      listIndent: 24,
      listBullet: TextStyle(color: colorScheme.onSurfaceVariant),
      listBulletPadding: const EdgeInsets.only(right: 4),
      tableHead: TextStyle(
        color: colorScheme.onSurface,
        fontWeight: FontWeight.bold,
      ),
      tableBody: TextStyle(color: colorScheme.onSurface),
      tableHeadAlign: TextAlign.center,
      tablePadding: const EdgeInsets.only(bottom: 4),
      tableBorder: TableBorder.all(
        color: colorScheme.onSurfaceVariant.withValues(alpha: 0.4),
      ),
      tableCellsPadding: const EdgeInsets.symmetric(
        horizontal: 8,
        vertical: 4,
      ),
      horizontalRuleDecoration: BoxDecoration(
        border: Border(
          top: BorderSide(color: colorScheme.onSurfaceVariant),
        ),
      ),
    );

    return MarkdownBody(
      data: content,
      selectable: true, // 支持选择复制
      syntaxHighlighter: _HighlightSyntaxHighlighter(),
      styleSheet: styleSheet,
    );
  }
}
