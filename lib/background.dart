// Chạy khi native khởi động Flutter ngầm (không có giao diện) để vẽ tờ lịch
// hôm nay, trong trường hợp chưa có ảnh vẽ sẵn.
//
// Giao thức trên kênh 'lich_bloc/background':
//   Flutter gọi 'getScreenSize'  -> native trả {width, height} (pixel)
//   Flutter gọi 'sheetReady'     -> gửi PNG (Uint8List) cho native
//   Flutter gọi 'sheetFailed'    -> báo lỗi (String)

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import 'data/app_store.dart';
import 'sheet/sheet_renderer.dart';

Future<void> runBackgroundRender() async {
  WidgetsFlutterBinding.ensureInitialized();
  const channel = MethodChannel('lich_bloc/background');
  try {
    final m = (await channel.invokeMapMethod<String, num>('getScreenSize'))!;
    final size = Size(m['width']!.toDouble(), m['height']!.toDouble());
    // Đọc kiểu tờ lịch và nhắc nhở người dùng đã lưu.
    final store = await AppStore.load();
    final today = DateTime.now();
    final png = await renderSheetPng(today, size, style: store.sheetStyle, reminders: store.sheetRemindersFor(today));
    await channel.invokeMethod('sheetReady', png);
  } catch (e) {
    await channel.invokeMethod('sheetFailed', '$e');
  }
}
