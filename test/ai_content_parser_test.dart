import 'package:flutter_test/flutter_test.dart';
import 'package:lingyu/core/services/ai_content_parser.dart';

void main() {
  group('parseAiContent', () {
    test('提取思考过程与 <Start>/<End> 最终文本', () {
      const raw = '''
<Thinking>
用户想要更正式的风格，需要保留核心观点。
</Thinking>
<Start>尊敬的客户，您的请求已处理完毕。</End>
【处理说明】已调整为正式语气。
''';

      final parsed = parseAiContent(raw);

      expect(parsed.thinking, contains('更正式'));
      expect(parsed.finalText, '尊敬的客户，您的请求已处理完毕。');
      expect(parsed.hasCopyMarkers, isTrue);
      // 思考过程不应出现在最终文本中
      expect(parsed.finalText, isNot(contains('思考')));
      expect(parsed.finalText, isNot(contains('处理说明')));
    });

    test('无复制标记时回退为去掉思考块后的完整内容', () {
      const raw = '''
<Thinking>简短思考。</Thinking>
这是普通回复。
''';

      final parsed = parseAiContent(raw);

      expect(parsed.thinking, '简短思考。');
      expect(parsed.finalText, '这是普通回复。');
      expect(parsed.hasCopyMarkers, isFalse);
    });

    test('标签大小写不敏感', () {
      const raw = '<thinking>想一下</thinking><start>结果</end>';

      final parsed = parseAiContent(raw);

      expect(parsed.thinking, '想一下');
      expect(parsed.finalText, '结果');
      expect(parsed.hasCopyMarkers, isTrue);
    });

    test('无标签时原样返回', () {
      const raw = '直接回答。';

      final parsed = parseAiContent(raw);

      expect(parsed.thinking, isNull);
      expect(parsed.finalText, '直接回答。');
      expect(parsed.hasCopyMarkers, isFalse);
    });

    test('流式中间态：<Start> 未闭合时标签也隐藏', () {
      const raw = '<Thinking>先分析。</Thinking>\n<Start>正在输出的';

      final parsed = parseAiContent(raw);

      expect(parsed.thinking, '先分析。');
      expect(parsed.finalText, '正在输出的');
      expect(parsed.finalText, isNot(contains('<Start>')));
      expect(parsed.finalText, isNot(contains('<End>')));
    });

    test('流式中间态：<Thinking> 未闭合时进入思考块', () {
      const raw = '<Thinking>正在思考中';

      final parsed = parseAiContent(raw);

      expect(parsed.thinking, '正在思考中');
      expect(parsed.finalText, isEmpty);
      expect(parsed.finalText, isNot(contains('<Thinking>')));
    });

    test('标签全部剥离，不残留任何标记', () {
      const raw = '前文 <Start>正文</End> 后文 </Thinking> 结尾';

      final parsed = parseAiContent(raw);

      expect(parsed.finalText, isNot(contains('<Start>')));
      expect(parsed.finalText, isNot(contains('</End>')));
      expect(parsed.finalText, isNot(contains('<Thinking>')));
    });
  });
}
