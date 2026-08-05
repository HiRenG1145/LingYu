import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../models/settings.dart';
import '../services/storage_service.dart';

/// 设置状态管理
///
/// 负责：读取/更新 API Key、模型、Base URL，并自动持久化。
class SettingsProvider extends StateNotifier<Settings> {
  final StorageService _storageService;

  SettingsProvider({required StorageService storageService})
      : _storageService = storageService,
        super(storageService.loadSettings());

  /// 更新 API Key 并持久化
  Future<void> setApiKey(String apiKey) async {
    state = state.copyWith(apiKey: apiKey);
    await _storageService.saveSettings(state);
  }

  /// 更新模型选择并持久化
  Future<void> setModel(String model) async {
    state = state.copyWith(model: model);
    await _storageService.saveSettings(state);
  }

  /// 更新 Base URL 并持久化
  Future<void> setBaseUrl(String baseUrl) async {
    state = state.copyWith(baseUrl: baseUrl);
    await _storageService.saveSettings(state);
  }

  /// 更新主题模式并持久化
  Future<void> setThemeMode(String themeMode) async {
    state = state.copyWith(themeMode: themeMode);
    await _storageService.saveSettings(state);
  }

  /// 更新"启用思考"开关并持久化
  Future<void> setEnableThinking(bool enableThinking) async {
    state = state.copyWith(enableThinking: enableThinking);
    await _storageService.saveSettings(state);
  }

  /// 更新"自定义字体"开关并持久化
  Future<void> setUseCustomFont(bool useCustomFont) async {
    state = state.copyWith(useCustomFont: useCustomFont);
    await _storageService.saveSettings(state);
  }

  /// 更新"聚焦模糊"开关并持久化
  Future<void> setEnableFocusBlur(bool enableFocusBlur) async {
    state = state.copyWith(enableFocusBlur: enableFocusBlur);
    await _storageService.saveSettings(state);
  }
}
