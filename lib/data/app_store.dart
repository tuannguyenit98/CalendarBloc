// Kho dữ liệu của app: sự kiện, ghi chú, người trong gia đình, cài đặt tờ lịch.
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
  final List<FamilyMember> members = [];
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
    // Bản cũ chỉ lưu hồ sơ con, dưới khóa 'children'.
    members
      ..clear()
      ..addAll((j['members'] as List? ?? j['children'] as List? ?? [])
          .map((e) => FamilyMember.fromJson(e as Map<String, dynamic>)));
    final s = j['sheet'] as Map<String, dynamic>?;
    if (s != null) {
      sheetStyle = const SheetStyle().copyWith(
        showHan: s['showHan'] as bool?,
        showQuote: s['showQuote'] as bool?,
        verticalBias: (s['verticalBias'] as num?)?.toDouble(),
        background: s['background'] == null ? null : Color(s['background'] as int),
        photoPath: _photoPathFor(s['photo'] as String?),
      );
      remindersOnSheet = s['reminders'] as bool? ?? true;
    }
  }

  Map<String, dynamic> toJson() => {
        'version': 1,
        'events': events.map((e) => e.toJson()).toList(),
        'notes': notes.values.where((n) => !n.isEmpty).map((n) => n.toJson()).toList(),
        'members': members.map((m) => m.toJson()).toList(),
        'sheet': {
          'showHan': sheetStyle.showHan,
          'showQuote': sheetStyle.showQuote,
          'verticalBias': sheetStyle.verticalBias,
          'background': sheetStyle.background.toARGB32(),
          if (sheetStyle.photoPath != null) 'photo': _baseName(sheetStyle.photoPath!),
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

  // ---------- Gia đình ----------

  /// Người trong nhà theo thứ tự: ông bà, bố mẹ, các con (lớn trước), người thân khác.
  List<FamilyMember> get sortedMembers => [...members]..sort((a, b) {
      final byRole = a.role.index.compareTo(b.role.index);
      if (byRole != 0) return byRole;
      final ab = a.birthDate, bb = b.birthDate;
      if (ab == null || bb == null) return (ab == null ? 1 : 0) - (bb == null ? 1 : 0);
      return ab.compareTo(bb);
    });

  /// Các con, dùng cho lịch tiêm.
  Iterable<FamilyMember> get childMembers => members.where((m) => m.role.isChild);

  /// Thêm người. Con có ngày sinh thì có thể tự tạo lịch tiêm chủng.
  Future<void> addMember(FamilyMember m, {bool withVaccines = true}) async {
    members.add(m);
    if (withVaccines && m.role.isChild && m.birthDate != null) events.addAll(vaccineEventsFor(m, newId));
    await _changed();
  }

  Future<void> updateMember(FamilyMember m) async {
    final i = members.indexWhere((x) => x.id == m.id);
    if (i >= 0) members[i] = m;
    await _changed();
  }

  Future<void> deleteMember(String id) async {
    members.removeWhere((m) => m.id == id);
    events.removeWhere((e) => e.memberId == id);
    await _changed();
  }

  FamilyMember? memberById(String? id) {
    if (id == null) return null;
    for (final m in members) {
      if (m.id == id) return m;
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

  // ---------- Ảnh nền màn hình khóa ----------
  //
  // Ảnh được chép vào cùng thư mục với lich_bloc.json; JSON chỉ lưu tên file,
  // vì trên iOS đường dẫn thư mục của app có thể đổi sau khi cập nhật.

  static String _baseName(String path) => path.split(Platform.pathSeparator).last;

  String? _photoPathFor(String? name) {
    final f = _file;
    if (name == null || f == null) return null;
    return '${f.parent.path}/$name';
  }

  /// Chép ảnh [sourcePath] (vừa chọn từ thư viện) vào thư mục của app và dùng
  /// làm nền phía sau tờ lịch. Ảnh cũ (nếu có) bị xóa.
  Future<void> setSheetPhoto(String sourcePath) async {
    final f = _file;
    if (f == null) return;
    await f.parent.create(recursive: true);
    final dot = sourcePath.lastIndexOf('.');
    final ext = dot > sourcePath.lastIndexOf(Platform.pathSeparator) ? sourcePath.substring(dot).toLowerCase() : '.jpg';
    // Tên mới mỗi lần chọn, để ảnh tờ lịch vẽ sẵn biết phải vẽ lại.
    final name = 'sheet_photo_${DateTime.now().microsecondsSinceEpoch}$ext';
    final copy = await File(sourcePath).copy('${f.parent.path}/$name');
    final old = sheetStyle.photoPath;
    sheetStyle = sheetStyle.copyWith(photoPath: copy.path);
    await _changed();
    await _deletePhoto(old);
  }

  /// Bỏ ảnh nền, quay về màu nền.
  Future<void> clearSheetPhoto() async {
    final old = sheetStyle.photoPath;
    if (old == null) return;
    sheetStyle = sheetStyle.copyWith(clearPhoto: true);
    await _changed();
    await _deletePhoto(old);
  }

  Future<void> _deletePhoto(String? path) async {
    if (path == null) return;
    try {
      final file = File(path);
      if (await file.exists()) await file.delete();
    } catch (e) {
      debugPrint('Không xóa được ảnh nền cũ: $e');
    }
  }
}
