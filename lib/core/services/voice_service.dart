import 'dart:io' show Platform;
import 'package:flutter/foundation.dart';
import 'package:speech_to_text/speech_to_text.dart';

/// 语音识别服务封装
///
/// 仅移动端（Android / iOS）使用 `speech_to_text` 包，识别中文。
/// 桌面端调用时直接返回 null（不抛异常）。
class VoiceService {
  final SpeechToText _speech = SpeechToText();

  bool _initialized = false;
  bool _isListening = false;
  String _lastWords = '';

  /// 语音识别是否可用（仅移动端）
  bool get isAvailable => !kIsWeb && (Platform.isAndroid || Platform.isIOS);

  /// 是否正在监听
  bool get isListening => _isListening;

  /// 初始化语音识别（重复调用只初始化一次）
  Future<bool> initialize() async {
    if (_initialized) return true;
    if (!isAvailable) return false;

    _initialized = await _speech.initialize(
      onStatus: (status) {
        // status: 'listening' / 'notListening' / 'done'
        if (status == SpeechToText.notListeningStatus ||
            status == SpeechToText.doneStatus) {
          _isListening = false;
        }
      },
      onError: (error) {
        // 识别出错时复位监听状态
        _isListening = false;
      },
    );
    return _initialized;
  }

  /// 启动语音识别
  ///
  /// 返回识别结果文本；识别失败 / 无有效内容 / 桌面端返回 null。
  /// 可通过 [stopListening] 提前结束并返回已识别的文本。
  Future<String?> startListening() async {
    if (!isAvailable || _isListening) return null;

    final ok = await initialize();
    if (!ok) return null;

    _lastWords = '';
    _isListening = true;

    try {
      // 优先使用简体中文；设备不支持时回退到其它中文 locale 或系统默认
      final localeId = await _resolveLocaleId();
      await _speech.listen(
        listenOptions: SpeechListenOptions(
          partialResults: true, // 实时累积识别结果
          localeId: localeId,
          listenFor: const Duration(seconds: 30), // 最长监听 30 秒
          pauseFor: const Duration(seconds: 5), // 静音 5 秒自动结束
        ),
        onResult: (result) {
          // 保存最新的识别结果（partial 与 final 都在此回调）
          if (result.recognizedWords.isNotEmpty) {
            _lastWords = result.recognizedWords;
          }
        },
      );
    } finally {
      _isListening = false;
    }

    final text = _lastWords.trim();
    return text.isEmpty ? null : text;
  }

  /// 停止语音识别
  Future<void> stopListening() async {
    if (!_isListening) return;
    await _speech.stop();
    _isListening = false;
  }

  /// 选择中文 locale（zh_CN 优先，否则任意 zh-*，再否则系统默认）
  Future<String?> _resolveLocaleId() async {
    final locales = await _speech.locales();
    if (locales.any((l) => l.localeId == 'zh_CN')) return 'zh_CN';
    final zhLocales = locales.where((l) => l.localeId.startsWith('zh')).toList();
    if (zhLocales.isNotEmpty) return zhLocales.first.localeId;
    return null; // null = 使用系统默认语言
  }
}
