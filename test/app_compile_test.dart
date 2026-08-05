import 'package:flutter_test/flutter_test.dart';
import 'package:lingyu/main.dart' as app;

void main() {
  test('App 入口及其依赖可完整编译', () {
    // 仅通过 import 触发编译器加载 main.dart 的完整依赖图，
    // 确保 UI / Provider / 桌面窗口 / 语音等模块均可编译。
    expect(app.main, isA<Function>());
  });
}
