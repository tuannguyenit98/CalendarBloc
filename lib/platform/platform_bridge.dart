// Cầu nối Flutter <-> code native (Kotlin / Swift).
// Tên kênh và tên hàm phải khớp với MainActivity.kt và AppDelegate.swift.

import 'package:flutter/services.dart';

abstract final class PlatformBridge {
  static const _channel = MethodChannel('lich_bloc/platform');

  /// Thư mục chứa ảnh tờ lịch vẽ sẵn (native đọc ảnh từ đây lúc 0h).
  static Future<String> sheetDirectory() async => (await _channel.invokeMethod<String>('getSheetDir'))!;

  /// Kích thước màn hình thật, tính bằng pixel.
  static Future<Size> screenSizePx() async {
    final m = (await _channel.invokeMapMethod<String, num>('getScreenSize'))!;
    return Size(m['width']!.toDouble(), m['height']!.toDouble());
  }

  /// Android: đặt ảnh làm hình nền màn hình khóa ngay.
  static Future<void> setLockWallpaper(Uint8List png) => _channel.invokeMethod('setLockWallpaper', png);

  /// Android: bật tự đổi tờ lịch lúc 0h (WorkManager).
  static Future<void> enableDaily() => _channel.invokeMethod('enableDaily');

  static Future<void> disableDaily() => _channel.invokeMethod('disableDaily');

  static Future<bool> isDailyEnabled() async => await _channel.invokeMethod<bool>('isDailyEnabled') ?? false;

  /// Hãng điện thoại (để hiện hướng dẫn tắt tối ưu pin cho đúng hãng).
  static Future<String> manufacturer() async => await _channel.invokeMethod<String>('manufacturer') ?? '';
}
