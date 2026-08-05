/// 消息角色枚举
enum MessageRole {
  user,
  assistant;

  /// 返回 API 调用使用的角色字符串
  String get apiValue {
    switch (this) {
      case MessageRole.user:
        return 'user';
      case MessageRole.assistant:
        return 'assistant';
    }
  }

  /// 从 API 返回的角色字符串转换
  static MessageRole fromApi(String role) {
    switch (role) {
      case 'user':
        return MessageRole.user;
      case 'assistant':
        return MessageRole.assistant;
      default:
        return MessageRole.user;
    }
  }
}

/// 聊天消息实体
///
/// 以 JSON 字符串形式通过 [Hive] 持久化存储。
class Message {
  /// 唯一标识符
  final String id;

  /// 消息角色：'user' 或 'assistant'
  final MessageRole role;

  /// 消息文本内容（支持 Markdown）
  final String content;

  /// 消息创建时间
  final DateTime timestamp;

  Message({
    required this.id,
    required this.role,
    required this.content,
    required this.timestamp,
  });

  /// 是否为用户发送的消息
  bool get isUser => role == MessageRole.user;

  /// 是否为 AI 回复的消息
  bool get isAssistant => role == MessageRole.assistant;

  // ========== JSON 序列化（用于 Hive 存储） ==========

  Map<String, dynamic> toJson() => {
        'id': id,
        'role': role.apiValue,
        'content': content,
        'timestamp': timestamp.millisecondsSinceEpoch,
      };

  factory Message.fromJson(Map<String, dynamic> json) => Message(
        id: json['id'] as String,
        role: MessageRole.fromApi(json['role'] as String),
        content: json['content'] as String,
        timestamp:
            DateTime.fromMillisecondsSinceEpoch(json['timestamp'] as int),
      );
}
