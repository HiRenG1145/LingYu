import 'dart:async';
import 'dart:ffi';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:ffi/ffi.dart';
import 'package:win32/win32.dart';

/// 屏幕捕获服务（仅 Windows 桌面端使用）
///
/// 用于"聚焦模糊"效果：快捷键打开悬浮窗时，抓取主屏幕画面，
/// 交给 UI 层模糊后作为背景，实现"屏幕模糊、软件清晰"的聚焦样式。
class ScreenCaptureService {
  ScreenCaptureService._();

  /// 单例
  static final ScreenCaptureService instance = ScreenCaptureService._();

  /// 捕获主屏幕并解码为 [ui.Image]（BGRA 32 位像素）。
  ///
  /// 解码时按 [downscale] 缩小输出图像：聚焦模式背景不需要高清原图，
  /// 小图放大 + 双线性插值即可呈现柔和模糊，同时大幅降低显存与绘制开销。
  ///
  /// 返回 `null` 表示捕获失败（此时调用方应回退为普通悬浮窗模式）。
  Future<ui.Image?> capturePrimaryScreen({int downscale = 3}) async {
    if (!Platform.isWindows) return null;

    // 1. 获取屏幕设备上下文与物理像素尺寸
    final hdcScreen = GetDC(NULL);
    if (hdcScreen == 0) return null;

    final width = GetSystemMetrics(SM_CXSCREEN);
    final height = GetSystemMetrics(SM_CYSCREEN);
    if (width <= 0 || height <= 0) {
      ReleaseDC(NULL, hdcScreen);
      return null;
    }

    // 2. 创建兼容位图并复制屏幕内容
    final hdcMem = CreateCompatibleDC(hdcScreen);
    final hBitmap = CreateCompatibleBitmap(hdcScreen, width, height);
    if (hdcMem == 0 || hBitmap == 0) {
      if (hBitmap != 0) DeleteObject(hBitmap);
      if (hdcMem != 0) DeleteDC(hdcMem);
      ReleaseDC(NULL, hdcScreen);
      return null;
    }

    final hOldBitmap = SelectObject(hdcMem, hBitmap);
    final copied =
        BitBlt(hdcMem, 0, 0, width, height, hdcScreen, 0, 0, SRCCOPY);
    if (copied == 0) {
      SelectObject(hdcMem, hOldBitmap);
      DeleteObject(hBitmap);
      DeleteDC(hdcMem);
      ReleaseDC(NULL, hdcScreen);
      return null;
    }

    // 3. 以 top-down BGRA 格式取出像素（biHeight 为负数表示自上而下）
    final bmi = calloc<BITMAPINFO>();
    bmi.ref.bmiHeader
      ..biSize = sizeOf<BITMAPINFOHEADER>()
      ..biWidth = width
      ..biHeight = -height
      ..biPlanes = 1
      ..biBitCount = 32
      ..biCompression = BI_RGB;

    final pixelCount = width * height * 4;
    final buffer = calloc<Uint8>(pixelCount);
    final gotLines =
        GetDIBits(hdcMem, hBitmap, 0, height, buffer, bmi, DIB_RGB_COLORS);

    // 4. 清理 GDI 资源
    SelectObject(hdcMem, hOldBitmap);
    DeleteObject(hBitmap);
    DeleteDC(hdcMem);
    ReleaseDC(NULL, hdcScreen);

    if (gotLines != height) {
      calloc.free(bmi);
      calloc.free(buffer);
      return null;
    }

    // 5. 解码为 Flutter 图像（decodeImageFromPixels 内部会拷贝像素，
    //    因此 await 完成后再释放原生缓冲区是安全的）
    final pixels = buffer.asTypedList(pixelCount);
    final completer = Completer<ui.Image>();
    final targetWidth = (width / downscale).round().clamp(1, width);
    final targetHeight = (height / downscale).round().clamp(1, height);
    ui.decodeImageFromPixels(
      pixels,
      width,
      height,
      ui.PixelFormat.bgra8888,
      completer.complete,
      targetWidth: targetWidth,
      targetHeight: targetHeight,
    );
    final image = await completer.future;

    calloc.free(bmi);
    calloc.free(buffer);
    return image;
  }

  /// 主屏幕物理像素尺寸（用于全屏覆盖，包含任务栏区域）
  ///
  /// 返回 `null` 表示获取失败。
  ui.Size? primaryScreenSize() {
    if (!Platform.isWindows) return null;
    final width = GetSystemMetrics(SM_CXSCREEN);
    final height = GetSystemMetrics(SM_CYSCREEN);
    if (width <= 0 || height <= 0) return null;
    return ui.Size(width.toDouble(), height.toDouble());
  }
}
