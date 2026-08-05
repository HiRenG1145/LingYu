/// 应用设置实体
///
/// 以 JSON 字符串形式通过 [Hive] 持久化存储。
class Settings {
  /// OpenAI 兼容 API Key
  final String apiKey;

  /// 用户自定义的模型标识符（默认 deepseek-v4-flash）
  final String model;

  /// API Base URL（默认 DeepSeek Anthropic 兼容端点）
  final String baseUrl;

  /// 主题模式：'system'（跟随系统）| 'light' | 'dark'
  final String themeMode;

  /// 是否启用 AI 思考过程（显示 <Thinking> 块）
  final bool enableThinking;

  /// 是否使用应用内置自定义字体（关闭则跟随系统默认字体）
  final bool useCustomFont;

  /// 是否启用"聚焦模糊"：快捷键打开悬浮窗时模糊屏幕背景，软件保持清晰
  final bool enableFocusBlur;

  Settings({
    this.apiKey = '',
    this.model = 'deepseek-v4-flash',
    this.baseUrl = 'https://api.deepseek.com/anthropic',
    this.themeMode = 'system',
    this.enableThinking = true,
    this.useCustomFont = false,
    this.enableFocusBlur = true,
  });

  /// 不可变更新：创建一个修改了部分字段的新 [Settings] 副本
  Settings copyWith({
    String? apiKey,
    String? model,
    String? baseUrl,
    String? themeMode,
    bool? enableThinking,
    bool? useCustomFont,
    bool? enableFocusBlur,
  }) {
    return Settings(
      apiKey: apiKey ?? this.apiKey,
      model: model ?? this.model,
      baseUrl: baseUrl ?? this.baseUrl,
      themeMode: themeMode ?? this.themeMode,
      enableThinking: enableThinking ?? this.enableThinking,
      useCustomFont: useCustomFont ?? this.useCustomFont,
      enableFocusBlur: enableFocusBlur ?? this.enableFocusBlur,
    );
  }

  // ========== JSON 序列化（用于 Hive 存储） ==========

  Map<String, dynamic> toJson() => {
        'apiKey': apiKey,
        'model': model,
        'baseUrl': baseUrl,
        'themeMode': themeMode,
        'enableThinking': enableThinking,
        'useCustomFont': useCustomFont,
        'enableFocusBlur': enableFocusBlur,
      };

  factory Settings.fromJson(Map<String, dynamic> json) => Settings(
        apiKey: json['apiKey'] as String? ?? '',
        model: json['model'] as String? ?? 'deepseek-v4-flash',
        baseUrl:
            json['baseUrl'] as String? ?? 'https://api.deepseek.com/anthropic',
        themeMode: json['themeMode'] as String? ?? 'system',
        // 兼容旧版本 Hive 数据：字段缺失或类型不符时回退默认值
        enableThinking:
            json['enableThinking'] is bool ? json['enableThinking'] as bool : true,
        useCustomFont:
            json['useCustomFont'] is bool ? json['useCustomFont'] as bool : false,
        // 聚焦模糊：旧版本数据缺失时默认开启
        enableFocusBlur: json['enableFocusBlur'] is bool
            ? json['enableFocusBlur'] as bool
            : true,
      );
}
