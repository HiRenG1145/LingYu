import 'dart:async';
import 'dart:convert';
import 'package:dio/dio.dart';
import '../models/settings.dart';

/// OpenAI / Anthropic 兼容 API 服务
///
/// 封装 [Dio] 进行 SSE（Server-Sent Events）流式调用，返回 [Stream<String>]
/// 逐块产出 AI 回复文本。
///
/// 自动识别协议：
/// - Base URL 含 `/anthropic` → Anthropic Messages API（`/v1/messages`）
/// - 其余 → OpenAI Chat Completions API（`/chat/completions`）
class ApiService {
  /// Anthropic Messages API 必填的 max_tokens 上限
  static const int _anthropicMaxTokens = 4096;

  /// Anthropic API 版本请求头
  static const String _anthropicVersion = '2023-06-01';

  final Dio _dio;

  ApiService() : _dio = Dio(BaseOptions(
    connectTimeout: const Duration(seconds: 15),
    receiveTimeout: const Duration(minutes: 5), // 流式输出可能较长
  ));

  /// 发送聊天请求并返回流式响应
  ///
  /// [messages] 格式：[{"role": "user", "content": "..."}, ...]，
  /// [settings] 提供 API Key、模型和 Base URL。
  ///
  /// 返回 [Stream<String>]，每个事件产出新增的文本增量（delta）。
  Stream<String> sendChatStream({
    required List<Map<String, String>> messages,
    required Settings settings,
  }) async* {
    // 检测协议：Base URL 含 /anthropic 走 Anthropic Messages API
    final isAnthropic = settings.baseUrl.toLowerCase().contains('/anthropic');

    final url = isAnthropic
        ? '${settings.baseUrl}/v1/messages'
        : '${settings.baseUrl}/chat/completions';

    final body = isAnthropic
        ? _buildAnthropicBody(messages, settings.model)
        : _buildOpenAiBody(messages, settings.model);

    final headers = isAnthropic
        ? {
            'x-api-key': settings.apiKey,
            'anthropic-version': _anthropicVersion,
            'Content-Type': 'application/json',
          }
        : {
            'Authorization': 'Bearer ${settings.apiKey}',
            'Content-Type': 'application/json',
          };

    try {
      final response = await _dio.post<ResponseBody>(
        url,
        data: body,
        options: Options(
          headers: headers,
          // 以流的方式接收响应体
          responseType: ResponseType.stream,
        ),
      );

      // 解析 SSE 流（先按 UTF-8 解码为字符串，再按行分割）
      final stream = utf8.decoder
          .bind(response.data!.stream)          // 字节流 → 字符串流
          .transform(const LineSplitter());      // 按行分割

      await for (final line in stream) {
        // SSE 数据行格式：data: {...}
        if (!line.startsWith('data: ')) continue;

        final jsonStr = line.substring(6); // 去掉 "data: " 前缀

        // 流结束标记（OpenAI 风格，部分兼容服务也会发）
        if (jsonStr.trim() == '[DONE]') break;

        try {
          final data = jsonDecode(jsonStr) as Map<String, dynamic>;
          // Anthropic 流：收到 message_stop 表示回复结束
          if (isAnthropic && data['type'] == 'message_stop') break;
          final text = isAnthropic
              ? _extractAnthropicDelta(data)
              : _extractOpenAiDelta(data);
          if (text != null && text.isNotEmpty) {
            yield text; // 产出增量文本
          }
        } catch (_) {
          // 解析失败时跳过该行（非标准 SSE 数据）
          continue;
        }
      }
    } on DioException catch (e) {
      // 将 Dio 错误转为可读消息
      final message = _parseError(e);
      yield '\n\n> ⚠️ $message';
    }
  }

  /// 构建 OpenAI Chat Completions 请求体
  Map<String, dynamic> _buildOpenAiBody(
    List<Map<String, String>> messages,
    String model,
  ) {
    return {
      'model': model,
      'messages': messages,
      'stream': true, // 启用 SSE 流式
    };
  }

  /// 构建 Anthropic Messages 请求体
  ///
  /// system 提示词提取到顶层字段；messages 只保留 user / assistant。
  Map<String, dynamic> _buildAnthropicBody(
    List<Map<String, String>> messages,
    String model,
  ) {
    final systemPrompts = messages
        .where((m) => m['role'] == 'system')
        .map((m) => m['content'] ?? '')
        .where((c) => c.isNotEmpty)
        .toList();

    final chatMessages = messages
        .where((m) => m['role'] != 'system')
        .map((m) => {'role': m['role'], 'content': m['content']})
        .toList();

    return {
      'model': model,
      'max_tokens': _anthropicMaxTokens,
      'stream': true,
      if (systemPrompts.isNotEmpty) 'system': systemPrompts.join('\n\n'),
      'messages': chatMessages,
    };
  }

  /// 从 OpenAI SSE 事件中提取文本增量
  String? _extractOpenAiDelta(Map<String, dynamic> data) {
    final choices = data['choices'] as List<dynamic>?;
    if (choices == null || choices.isEmpty) return null;
    final delta = choices[0]['delta'] as Map<String, dynamic>?;
    return delta?['content'] as String?;
  }

  /// 从 Anthropic SSE 事件中提取文本增量
  ///
  /// 文本增量来自 `content_block_delta`（delta.type == 'text_delta'）。
  String? _extractAnthropicDelta(Map<String, dynamic> data) {
    final type = data['type'] as String?;
    if (type != 'content_block_delta') return null;

    final delta = data['delta'] as Map<String, dynamic>?;
    if (delta?['type'] != 'text_delta') return null;
    return delta?['text'] as String?;
  }

  /// 构建消息列表（将历史消息 + 系统提示词 + 新消息合并）
  List<Map<String, String>> buildMessages({
    required List<Map<String, String>> history,
    String? systemPrompt,
    required String userMessage,
  }) {
    final List<Map<String, String>> result = [];

    // 系统提示词（如润色、翻译等场景）
    if (systemPrompt != null && systemPrompt.isNotEmpty) {
      result.add({'role': 'system', 'content': systemPrompt});
    }

    // 历史消息（已按时间排序）
    result.addAll(history);

    // 当前用户消息
    result.add({'role': 'user', 'content': userMessage});

    return result;
  }

  /// 解析 DioException 为用户可读的错误提示
  String _parseError(DioException e) {
    switch (e.type) {
      case DioExceptionType.connectionTimeout:
        return '连接超时，请检查网络';
      case DioExceptionType.receiveTimeout:
        return '响应超时，请重试';
      case DioExceptionType.connectionError:
        return '无法连接服务器，请检查 Base URL 和网络';
      case DioExceptionType.badResponse:
        final status = e.response?.statusCode ?? 0;
        // 优先展示服务端返回的具体错误信息
        final serverMessage = _extractServerMessage(e.response?.data);
        if (status == 401 || status == 403) {
          return serverMessage ?? 'API Key 无效，请在设置中重新配置';
        } else if (status == 429) {
          return serverMessage ?? '请求频率过高，请稍后重试';
        } else if (status >= 500) {
          return serverMessage ?? '服务器错误（$status），请稍后重试';
        }
        return serverMessage ?? '请求失败（$status）';
      default:
        return '网络错误：${e.message}';
    }
  }

  /// 从错误响应体提取服务端错误消息（兼容 OpenAI / Anthropic 格式）
  String? _extractServerMessage(Object? data) {
    if (data is! Map) return null;
    final error = data['error'];
    if (error is Map) {
      final message = error['message'];
      if (message is String && message.isNotEmpty) return message;
    }
    final message = data['message'];
    if (message is String && message.isNotEmpty) return message;
    return null;
  }
}
