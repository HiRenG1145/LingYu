import 'dart:convert';
import 'package:hive_flutter/hive_flutter.dart';
import '../models/message.dart';
import '../models/settings.dart';

/// 本地持久化服务
///
/// 使用 [Hive] 存储对话历史和用户设置。
/// - 消息存储在 `messages` 盒子中，每条消息以 JSON 字符串形式保存
/// - 设置存储在 `settings` 盒子中
class StorageService {
  static const String _messagesBox = 'messages';
  static const String _settingsBox = 'settings';
  static const String _settingsKey = 'user_settings';

  late Box<String> _messagesBoxInstance;
  late Box<String> _settingsBoxInstance;

  /// 初始化 Hive 并打开所需盒子
  Future<void> init() async {
    // 初始化 Hive（hive_flutter 需要在 WidgetsFlutterBinding 之后调用）
    await Hive.initFlutter();

    _messagesBoxInstance = await Hive.openBox<String>(_messagesBox);
    _settingsBoxInstance = await Hive.openBox<String>(_settingsBox);
  }

  // ==================== 消息管理 ====================

  /// 保存单条消息（追加到列表末尾）
  Future<void> saveMessage(Message message) async {
    final jsonStr = jsonEncode(message.toJson());
    await _messagesBoxInstance.add(jsonStr);
  }

  /// 批量保存消息
  Future<void> saveMessages(List<Message> messages) async {
    final futures = messages.map((m) {
      final jsonStr = jsonEncode(m.toJson());
      return _messagesBoxInstance.add(jsonStr);
    });
    await Future.wait(futures);
  }

  /// 加载最近 [limit] 条消息（默认 50 条）
  List<Message> loadMessages({int limit = 50}) {
    final allMessages = _messagesBoxInstance.values
        .map((jsonStr) => Message.fromJson(jsonDecode(jsonStr) as Map<String, dynamic>))
        .toList();

    // 已按插入顺序排列，取最新的 limit 条
    if (allMessages.length <= limit) return allMessages;
    return allMessages.sublist(allMessages.length - limit);
  }

  /// 获取消息总数
  int get messageCount => _messagesBoxInstance.length;

  // ==================== 设置管理 ====================

  /// 保存用户设置
  Future<void> saveSettings(Settings settings) async {
    final jsonStr = jsonEncode(settings.toJson());
    await _settingsBoxInstance.put(_settingsKey, jsonStr);
  }

  /// 加载用户设置（若无已保存设置则返回默认值）
  Settings loadSettings() {
    final jsonStr = _settingsBoxInstance.get(_settingsKey);
    if (jsonStr == null) return Settings();
    return Settings.fromJson(jsonDecode(jsonStr) as Map<String, dynamic>);
  }

  // ==================== 清理 ====================

  /// 清空所有对话历史
  Future<void> clearHistory() async {
    await _messagesBoxInstance.clear();
  }

  /// 关闭所有 Hive 盒子
  Future<void> close() async {
    await _messagesBoxInstance.close();
    await _settingsBoxInstance.close();
  }
}
