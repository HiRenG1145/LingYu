import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lingyu/utils/constants.dart';

void main() {
  test('AppTheme.light 与 dark 亮度不同', () {
    final light = AppTheme.light();
    final dark = AppTheme.dark();

    expect(light.brightness, Brightness.light);
    expect(dark.brightness, Brightness.dark);
    // 背景色应随主题变化
    expect(light.scaffoldBackgroundColor, isNot(dark.scaffoldBackgroundColor));
  });

  test('themeModeFrom 字符串映射', () {
    expect(AppTheme.themeModeFrom('system'), ThemeMode.system);
    expect(AppTheme.themeModeFrom('light'), ThemeMode.light);
    expect(AppTheme.themeModeFrom('dark'), ThemeMode.dark);
    expect(AppTheme.themeModeFrom('unknown'), ThemeMode.system);
  });

  test('自定义字体开关影响 fontFamily', () {
    // 不传字体：使用默认字体（非自定义字体）
    expect(
      AppTheme.light().textTheme.bodyMedium?.fontFamily,
      isNot(AppTheme.customFontFamily),
    );
    expect(
      AppTheme.dark().textTheme.bodyMedium?.fontFamily,
      isNot(AppTheme.customFontFamily),
    );
    // 传入字体：全局应用自定义字体
    expect(
      AppTheme.light(fontFamily: AppTheme.customFontFamily)
          .textTheme
          .bodyMedium
          ?.fontFamily,
      AppTheme.customFontFamily,
    );
    expect(
      AppTheme.dark(fontFamily: AppTheme.customFontFamily)
          .textTheme
          .bodyMedium
          ?.fontFamily,
      AppTheme.customFontFamily,
    );
  });

  testWidgets('开启自定义字体时 Text 使用内置字体', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light(fontFamily: AppTheme.customFontFamily),
        home: const Scaffold(body: Text('灵羽字体测试')),
      ),
    );

    final context = tester.element(find.text('灵羽字体测试'));
    final style = DefaultTextStyle.of(context).style;
    expect(style.fontFamily, AppTheme.customFontFamily);
  });

  testWidgets('关闭自定义字体时 Text 使用默认字体', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light(),
        home: const Scaffold(body: Text('默认字体')),
      ),
    );
    final context2 = tester.element(find.text('默认字体'));
    expect(
      DefaultTextStyle.of(context2).style.fontFamily,
      isNot(AppTheme.customFontFamily),
    );
  });
}
