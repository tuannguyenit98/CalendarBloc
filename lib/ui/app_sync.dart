// Mỗi khi dữ liệu đổi: hẹn lại nhắc nhở và vẽ lại ảnh tờ lịch 14 ngày tới.
// Gộp các thay đổi liên tiếp (gõ ghi chú, kéo thanh trượt) thành một lần.

import 'dart:async';
import 'dart:io';

import 'package:flutter/widgets.dart';

import '../data/app_store.dart';
import '../notifications/reminder_scheduler.dart';
import '../platform/platform_bridge.dart';
import '../sheet/sheet_renderer.dart';

class AppSync {
  AppSync(this.store);

  final AppStore store;
  Timer? _timer;
  Future<void> _running = Future.value();

  void start() {
    store.addListener(schedule);
    syncNow();
  }

  void schedule() {
    _timer?.cancel();
    _timer = Timer(const Duration(milliseconds: 900), syncNow);
  }

  Future<void> syncNow() => _running = _running.then((_) => _sync());

  Future<void> _sync() async {
    try {
      // Xin quyền thông báo khi đã có việc cần nhắc (không hỏi ngay lúc mới cài).
      if (store.activeEvents.isNotEmpty) await ReminderScheduler.instance.requestPermissionsOnce();
      await ReminderScheduler.instance.rescheduleAll(store);
    } catch (e) {
      debugPrint('Hẹn nhắc nhở lỗi: $e');
    }
    if (!Platform.isAndroid && !Platform.isIOS) return;
    try {
      final dir = Directory(await PlatformBridge.sheetDirectory());
      final size = await PlatformBridge.screenSizePx();
      await SheetCache(dir).fill(sizePx: size, style: store.sheetStyle, remindersFor: store.sheetRemindersFor);
    } catch (e) {
      debugPrint('Vẽ sẵn tờ lịch lỗi: $e');
    }
  }
}

/// Đưa [AppStore] xuống cây widget; widget nào gọi [StoreScope.of] sẽ tự vẽ lại khi dữ liệu đổi.
class StoreScope extends InheritedNotifier<AppStore> {
  const StoreScope({super.key, required AppStore store, required super.child}) : super(notifier: store);

  static AppStore of(BuildContext context) => context.dependOnInheritedWidgetOfExactType<StoreScope>()!.notifier!;

  static AppStore read(BuildContext context) => context.getInheritedWidgetOfExactType<StoreScope>()!.notifier!;
}
