// Hẹn thông báo nhắc nhở có âm thanh.
//
// Cách làm: mỗi khi dữ liệu thay đổi hoặc mở app, hủy hết rồi hẹn lại các lần
// nhắc trong [horizonDays] ngày tới, tối đa [maxPending] thông báo (iOS chỉ giữ
// được 64 thông báo hẹn trước). Vì vậy app cần được mở ít nhất mỗi tháng một lần
// để hẹn tiếp (mỗi lần mở app đều hẹn lại).
//
// Hai mức:
//  - Thông báo: kêu một lần âm đã chọn.
//  - Báo thức: Android kêu lặp liên tục, hiện toàn màn hình kể cả khi khóa máy,
//    đi theo âm lượng báo thức. iOS: thông báo có âm thanh (tối đa 30 giây);
//    báo thức thật trên iOS 26+ cần AlarmKit (chưa làm).

import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_timezone/flutter_timezone.dart';
import 'package:timezone/data/latest_all.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

import '../data/app_store.dart';
import '../data/models.dart';
import '../data/recurrence.dart';
import '../lunar/lunar_calendar.dart';

class ReminderScheduler {
  ReminderScheduler._();
  static final instance = ReminderScheduler._();

  static const int horizonDays = 30;
  static const int maxPending = 60;

  /// Android: cờ FLAG_INSISTENT, âm báo lặp tới khi người dùng mở/tắt.
  static const int _flagInsistent = 4;

  final _plugin = FlutterLocalNotificationsPlugin();
  bool _ready = false;
  bool _exactAllowed = true;

  Future<void> init() async {
    if (_ready) return;
    tzdata.initializeTimeZones();
    try {
      final info = await FlutterTimezone.getLocalTimezone();
      tz.setLocalLocation(tz.getLocation(info.identifier));
    } catch (_) {
      tz.setLocalLocation(tz.getLocation('Asia/Ho_Chi_Minh'));
    }
    await _plugin.initialize(
      settings: const InitializationSettings(
        android: AndroidInitializationSettings('@mipmap/ic_launcher'),
        iOS: DarwinInitializationSettings(
          requestAlertPermission: false,
          requestSoundPermission: false,
          requestBadgePermission: false,
        ),
      ),
    );
    _ready = true;
  }

  bool _asked = false;

  /// Như [requestPermissions] nhưng chỉ hỏi một lần mỗi lần mở app.
  Future<void> requestPermissionsOnce() async {
    if (_asked) return;
    _asked = true;
    await requestPermissions();
  }

  /// Xin quyền thông báo (Android 13+, iOS) và quyền báo đúng giờ (Android 12+).
  Future<void> requestPermissions() async {
    await init();
    if (Platform.isAndroid) {
      final android = _plugin.resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>();
      await android?.requestNotificationsPermission();
      _exactAllowed = await android?.canScheduleExactNotifications() ?? true;
      if (!_exactAllowed) {
        await android?.requestExactAlarmsPermission();
        _exactAllowed = await android?.canScheduleExactNotifications() ?? false;
      }
    } else if (Platform.isIOS) {
      await _plugin
          .resolvePlatformSpecificImplementation<IOSFlutterLocalNotificationsPlugin>()
          ?.requestPermissions(alert: true, sound: true, badge: true);
    }
  }

  NotificationDetails _details(ReminderSound sound, {required bool alarm}) {
    final hasCustom = sound.id.isNotEmpty;
    final channelId = '${alarm ? 'bao_thuc' : 'nhac'}_${hasCustom ? sound.id : 'mac_dinh'}';
    final channelName = '${alarm ? 'Báo thức' : 'Nhắc nhở'} · ${sound.label}';
    return NotificationDetails(
      android: AndroidNotificationDetails(
        channelId,
        channelName,
        channelDescription: alarm
            ? 'Kêu liên tục, hiện toàn màn hình cho tới khi tắt'
            : 'Nhắc việc, giỗ, tiêm chủng',
        importance: Importance.max,
        priority: Priority.high,
        playSound: true,
        sound: hasCustom ? RawResourceAndroidNotificationSound(sound.id) : null,
        category: alarm ? AndroidNotificationCategory.alarm : AndroidNotificationCategory.reminder,
        fullScreenIntent: alarm,
        audioAttributesUsage: alarm ? AudioAttributesUsage.alarm : AudioAttributesUsage.notification,
        additionalFlags: alarm ? Int32List.fromList([_flagInsistent]) : null,
        visibility: NotificationVisibility.public,
      ),
      iOS: DarwinNotificationDetails(
        presentAlert: true,
        presentBanner: true,
        presentSound: true,
        sound: hasCustom ? '${sound.id}.wav' : null,
        interruptionLevel: alarm ? InterruptionLevel.timeSensitive : InterruptionLevel.active,
      ),
    );
  }

  /// Nội dung một lần nhắc, ví dụ "Còn 1 ngày · 12/3 âm lịch".
  static String bodyFor(Occurrence o, int before) {
    final when = switch (before) {
      0 => o.event.minutes == null ? 'Hôm nay' : 'Bây giờ, ${o.event.timeLabel}',
      < 60 => 'Còn $before phút (${o.event.timeLabel})',
      < 1440 => 'Còn ${before ~/ 60} giờ (${o.event.timeLabel})',
      _ => before == 1440 ? 'Ngày mai' : 'Còn ${before ~/ 1440} ngày',
    };
    final l = solarToLunar(o.date);
    final lunar = 'âm ${l.day}/${l.month}${l.isLeapMonth ? ' nhuận' : ''}';
    return '$when · ${o.date.day}/${o.date.month} ($lunar)';
  }

  /// Các lần nhắc cần hẹn (thời điểm, lần xảy ra, phút nhắc trước), sắp theo giờ.
  static List<(DateTime, Occurrence, int)> plan(AppStore store, DateTime now) {
    final to = now.add(const Duration(days: horizonDays));
    // Lấy thêm vài ngày phía sau để nhắc trước 3 ngày vẫn đủ.
    final occ = occurrencesBetween(store.activeEvents, now, to.add(const Duration(days: 3)));
    final out = <(DateTime, Occurrence, int)>[];
    for (final o in occ) {
      for (final before in o.event.remindBefore) {
        final fire = o.at.subtract(Duration(minutes: before));
        if (fire.isAfter(now) && fire.isBefore(to)) out.add((fire, o, before));
      }
    }
    out.sort((a, b) => a.$1.compareTo(b.$1));
    return out.take(maxPending).toList();
  }

  Future<int> rescheduleAll(AppStore store) async {
    await init();
    await _plugin.cancelAllPendingNotifications();
    final items = plan(store, DateTime.now());
    var id = 1000;
    for (final (fire, o, before) in items) {
      final e = o.event;
      try {
        await _plugin.zonedSchedule(
          id: id++,
          scheduledDate: tz.TZDateTime.from(fire, tz.local),
          title: e.title,
          body: bodyFor(o, before),
          payload: '${e.id}|${dateKey(o.date)}',
          notificationDetails: _details(e.sound, alarm: e.alarm && before == 0),
          androidScheduleMode: !_exactAllowed
              ? AndroidScheduleMode.inexactAllowWhileIdle
              : (e.alarm && before == 0 ? AndroidScheduleMode.alarmClock : AndroidScheduleMode.exactAllowWhileIdle),
        );
      } catch (err) {
        debugPrint('Không hẹn được nhắc "${e.title}": $err');
      }
    }
    return items.length;
  }

  /// Phát thử âm báo ngay (nút "Nghe thử" trong màn hình sửa sự kiện).
  Future<void> preview(ReminderSound sound, {bool alarm = false}) async {
    await init();
    await _plugin.show(
      id: 1,
      title: 'Nghe thử: ${sound.label}',
      body: alarm ? 'Mức báo thức kêu liên tục cho tới khi bạn mở hoặc tắt' : 'Âm nhắc nhở',
      notificationDetails: _details(sound, alarm: alarm),
    );
  }
}
