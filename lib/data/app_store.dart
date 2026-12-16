// Kho dữ liệu của app: sự kiện, ghi chú, con, cài đặt tờ lịch.
// Lưu thành một file JSON trong thư mục Application Support, đọc được cả khi
// app chạy ngầm (vẽ tờ lịch lúc 0h).

import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'dart:ui' show Color;

import 'package:flutter/foundation.dart';
import 'package:path_provider/path_provider.dart';

import '../sheet/sheet_painter.dart';
import 'models.dart';
import 'recurrence.dart';
import 'vaccine_schedule.dart';

class AppStore extends ChangeNotifier {
  AppStore({File? file}) : _file = file;

  final File? _file;
  final List<EventItem> events = [];
  final Map<String, DayNote> notes = {};
  final List<Child> children = [];
  SheetStyle sheetStyle = const SheetStyle();

  /// In nhắc nhở trong ngày lên tờ lịch.
  bool remindersOnSheet = true;

  static const _fileName = 'lich_bloc.json';

  static Future<File> defaultFile() async {
    final dir = await getApplicationSupportDirectory();
    return File('${dir.path}/$_fileName');
  }

  /// Đọc kho dữ liệu từ đĩa (file chưa có thì kho rỗng).
  static Future<AppStore> load({File? file}) async {
    final store = AppStore(file: file ?? await defaultFile());
    final f = store._file!;
    if (await f.exists()) {
      try {
        store._fromJson(jsonDecode(await f.readAsString()) as Map<String, dynamic>);
      } catch (e) {
        debugPrint('Không đọc được dữ liệu: $e');
      }
    }
    return store;
  }

  void _fromJson(Map<String, dynamic> j) {
    events
      ..clear()
      ..addAll((j['events'] as List? ?? []).map((e) => EventItem.fromJson(e as Map<String, dynamic>)));
    notes.clear();
    for (final n in (j['notes'] as List? ?? [])) {
      final note = DayNote.fromJson(n as Map<String, dynamic>);
      notes[dateKey(note.date)] = note;
    }
    children
      ..clear()
      ..addAll((j['children'] as List? ?? []).map((e) => Child.fromJson(e as Map<String, dynamic>)));
    final s = j['sheet'] as Map<String, dynamic>?;
    if (s != null) {
      sheetStyle = const SheetStyle().copyWith(
        showHan: s['showHan'] as bool?,
        showQuote: s['showQuote'] as bool?,
        verticalBias: (s['verticalBias'] as num?)?.toDouble(),
        background: s['background'] == null ? null : Color(s['background'] as int),
      );
      remindersOnSheet = s['reminders'] as bool? ?? true;
    }
  }

  Map<String, dynamic> toJson() => {
        'version': 1,
        'events': events.map((e) => e.toJson()).toList(),
        'notes': notes.values.where((n) => !n.isEmpty).map((n) => n.toJson()).toList(),
        'children': children.map((c) => c.toJson()).toList(),
        'sheet': {
          'showHan': sheetStyle.showHan,
          'showQuote': sheetStyle.showQuote,
          'verticalBias': sheetStyle.verticalBias,
          'background': sheetStyle.background.toARGB32(),
          'reminders': remindersOnSheet,
        },
      };

  Future<void> _save() async {
    final f = _file;
    if (f == null) return;
    await f.parent.create(recursive: true);
    // Ghi ra file tạm rồi đổi tên, để không hỏng dữ liệu nếu app bị tắt giữa chừng.
    final tmp = File('${f.path}.tmp');
    await tmp.writeAsString(jsonEncode(toJson()), flush: true);
    await tmp.rename(f.path);
  }

  Future<void> _changed() async {
    notifyListeners();
    await _save();
  }

  static final _rnd = Random();
  static String newId() =>
      '${DateTime.now().microsecondsSinceEpoch.toRadixString(36)}${_rnd.nextInt(1 << 20).toRadixString(36)}';

  // ---------- Sự kiện ----------

  Future<void> upsertEvent(EventItem e) async {
    final i = events.indexWhere((x) => x.id == e.id);
    if (i >= 0) {
      events[i] = e;
    } else {
      events.add(e);
    }
    await _changed();
  }

  Future<void> deleteEvent(String id) async {
    events.removeWhere((e) => e.id == id);
    await _changed();
  }

  Future<void> setDone(EventItem e, bool done) async {
    e.done = done;
    await _changed();
  }

  /// Sự kiện còn cần nhắc (bỏ việc một lần đã xong).
  Iterable<EventItem> get activeEvents => events.where((e) => !(e.done && e.repeat == Repeat.none));

  List<Occurrence> occurrencesOnDay(DateTime day) => occurrencesOn(events, day);

  /// Những dòng nhắc in lên tờ lịch của ngày [day].
  List<String> sheetRemindersFor(DateTime day) {
    if (!remindersOnSheet) return const [];
    return [
      for (final o in occurrencesOn(activeEvents, day))
        o.event.minutes == null ? o.event.title : '${o.event.timeLabel} ${o.event.title}',
    ];
  }

  /// Thêm nhanh nhắc Mùng 1 và Rằm hằng tháng (âm lịch).
  Future<void> addMung1RamReminders() async {
    final today = dateOnly(DateTime.now());
    for (final (day, title) in [(1, 'Mùng 1'), (15, 'Rằm')]) {
      if (events.any((e) => e.repeat == Repeat.monthlyLunar && e.lunarDay == day)) continue;
      events.add(EventItem(
        id: newId(),
        title: title,
        kind: EventKind.gio,
        startDate: today,
        lunarDay: day,
        repeat: Repeat.monthlyLunar,
        remindBefore: const [1440, 0],
        sound: ReminderSound.chuongChua,
      ));
    }
    await _changed();
  }

  // ---------- Ghi chú ----------

  DayNote noteFor(DateTime day) => notes[dateKey(day)] ?? DayNote(date: dateOnly(day));

  Future<void> saveNote(DayNote note) async {
    notes[dateKey(note.date)] = note;
    await _changed();
  }

  // ---------- Con ----------

  Future<void> addChild(Child c, {bool withVaccines = true}) async {
    children.add(c);
    if (withVaccines) events.addAll(vaccineEventsFor(c, newId));
    await _changed();
  }

  Future<void> updateChild(Child c) async {
    final i = children.indexWhere((x) => x.id == c.id);
    if (i >= 0) children[i] = c;
    await _changed();
  }

  Future<void> deleteChild(String id) async {
    children.removeWhere((c) => c.id == id);
    events.removeWhere((e) => e.childId == id);
    await _changed();
  }

  Child? childById(String? id) {
    if (id == null) return null;
    for (final c in children) {
      if (c.id == id) return c;
    }
    return null;
  }

  // ---------- Tờ lịch ----------

  Future<void> setSheetStyle(SheetStyle style) async {
    sheetStyle = style;
    await _changed();
  }

  Future<void> setRemindersOnSheet(bool on) async {
    remindersOnSheet = on;
    await _changed();
  }
}
