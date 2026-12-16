// Mô hình dữ liệu của app. Lưu dạng JSON (xem app_store.dart).

import 'dart:ui' show Color;

enum EventKind {
  personal('Việc cá nhân'),
  gio('Giỗ, cúng lễ'),
  family('Việc của người nhà'),
  vaccine('Tiêm chủng');

  const EventKind(this.label);
  final String label;

  /// Đọc từ JSON; dữ liệu cũ lưu 'child' cho việc của con.
  static EventKind fromName(String name) => name == 'child' ? family : values.byName(name);
}

enum Repeat {
  none('Không lặp'),
  daily('Hằng ngày'),
  weekly('Hằng tuần'),
  monthlySolar('Hằng tháng (dương lịch)'),
  monthlyLunar('Hằng tháng (âm lịch)'),
  yearlySolar('Hằng năm (dương lịch)'),
  yearlyLunar('Hằng năm (âm lịch)');

  const Repeat(this.label);
  final String label;

  bool get isLunar => this == monthlyLunar || this == yearlyLunar;
}

/// Âm báo. [id] là tên file âm thanh (không đuôi) trong android/app/src/main/res/raw
/// và ios/Runner (đuôi .wav).
enum ReminderSound {
  chuongGio('chuong_gio', 'Chuông gió'),
  chuongChua('chuong_chua', 'Chuông chùa'),
  moGo('mo_go', 'Mõ gỗ'),
  system('', 'Âm mặc định của máy');

  const ReminderSound(this.id, this.label);
  final String id;
  final String label;
}

/// Các mốc nhắc trước, tính bằng phút.
const Map<int, String> remindOptions = {
  0: 'Đúng giờ',
  15: 'Trước 15 phút',
  60: 'Trước 1 giờ',
  1440: 'Trước 1 ngày',
  4320: 'Trước 3 ngày',
};

DateTime dateOnly(DateTime d) => DateTime(d.year, d.month, d.day);

String dateKey(DateTime d) =>
    '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

DateTime parseDateKey(String s) {
  final p = s.split('-').map(int.parse).toList();
  return DateTime(p[0], p[1], p[2]);
}

class EventItem {
  EventItem({
    required this.id,
    required this.title,
    required this.kind,
    required this.startDate,
    this.memberId,
    this.lunarDay,
    this.lunarMonth,
    this.lunarLeap = false,
    this.minutes,
    this.repeat = Repeat.none,
    List<int>? remindBefore,
    this.sound = ReminderSound.chuongGio,
    this.alarm = false,
    this.done = false,
    this.note,
  }) : remindBefore = remindBefore ?? [0];

  final String id;
  String title;
  EventKind kind;

  /// Người trong gia đình mà việc này thuộc về (null = cả nhà).
  String? memberId;

  /// Ngày dương của lần đầu tiên.
  DateTime startDate;

  /// Ngày, tháng âm của lần đầu (dùng cho lặp theo âm lịch).
  int? lunarDay;
  int? lunarMonth;
  bool lunarLeap;

  /// Giờ trong ngày tính bằng phút từ 0h. null = cả ngày (nhắc lúc 7:00).
  int? minutes;
  Repeat repeat;
  List<int> remindBefore;
  ReminderSound sound;

  /// Mức báo thức: kêu liên tục, hiện toàn màn hình cho tới khi tắt.
  bool alarm;

  /// Đã xong (dùng cho việc một lần, mũi tiêm).
  bool done;
  String? note;

  static const int allDayRemindMinutes = 7 * 60;

  String get timeLabel {
    final m = minutes;
    if (m == null) return 'Cả ngày';
    return '${(m ~/ 60).toString().padLeft(2, '0')}:${(m % 60).toString().padLeft(2, '0')}';
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'title': title,
        'kind': kind.name,
        'memberId': memberId,
        'startDate': dateKey(startDate),
        'lunarDay': lunarDay,
        'lunarMonth': lunarMonth,
        'lunarLeap': lunarLeap,
        'minutes': minutes,
        'repeat': repeat.name,
        'remindBefore': remindBefore,
        'sound': sound.name,
        'alarm': alarm,
        'done': done,
        'note': note,
      };

  factory EventItem.fromJson(Map<String, dynamic> j) => EventItem(
        id: j['id'] as String,
        title: j['title'] as String,
        kind: EventKind.fromName(j['kind'] as String),
        memberId: (j['memberId'] ?? j['childId']) as String?,
        startDate: parseDateKey(j['startDate'] as String),
        lunarDay: j['lunarDay'] as int?,
        lunarMonth: j['lunarMonth'] as int?,
        lunarLeap: j['lunarLeap'] as bool? ?? false,
        minutes: j['minutes'] as int?,
        repeat: Repeat.values.byName(j['repeat'] as String),
        remindBefore: (j['remindBefore'] as List?)?.cast<int>() ?? [0],
        sound: ReminderSound.values.byName(j['sound'] as String? ?? 'chuongGio'),
        alarm: j['alarm'] as bool? ?? false,
        done: j['done'] as bool? ?? false,
        note: j['note'] as String?,
      );
}

class ChecklistItem {
  ChecklistItem(this.text, {this.done = false});
  String text;
  bool done;

  Map<String, dynamic> toJson() => {'text': text, 'done': done};
  factory ChecklistItem.fromJson(Map<String, dynamic> j) =>
      ChecklistItem(j['text'] as String, done: j['done'] as bool? ?? false);
}

/// Ghi chú ở mặt sau tờ lịch của một ngày.
class DayNote {
  DayNote({required this.date, this.text = '', List<ChecklistItem>? items}) : items = items ?? [];

  final DateTime date;
  String text;
  List<ChecklistItem> items;

  bool get isEmpty => text.trim().isEmpty && items.isEmpty;

  Map<String, dynamic> toJson() => {
        'date': dateKey(date),
        'text': text,
        'items': items.map((e) => e.toJson()).toList(),
      };

  factory DayNote.fromJson(Map<String, dynamic> j) => DayNote(
        date: parseDateKey(j['date'] as String),
        text: j['text'] as String? ?? '',
        items: (j['items'] as List? ?? []).map((e) => ChecklistItem.fromJson(e as Map<String, dynamic>)).toList(),
      );
}

/// Vai trò trong gia đình, theo thứ tự hiển thị (ông bà, bố mẹ, con, người khác).
enum FamilyRole {
  ongNoi('Ông nội', 'Ông bà'),
  baNoi('Bà nội', 'Ông bà'),
  ongNgoai('Ông ngoại', 'Ông bà'),
  baNgoai('Bà ngoại', 'Ông bà'),
  bo('Bố', 'Bố mẹ'),
  me('Mẹ', 'Bố mẹ'),
  con('Con', 'Các con'),
  khac('Người thân khác', 'Người thân khác');

  const FamilyRole(this.label, this.group);
  final String label;

  /// Tên nhóm trên tab Gia đình.
  final String group;

  bool get isChild => this == con;
}

class FamilyMember {
  FamilyMember({
    required this.id,
    required this.name,
    required this.color,
    this.role = FamilyRole.con,
    this.birthDate,
  });

  final String id;
  String name;
  FamilyRole role;

  /// Bắt buộc với con (để tạo lịch tiêm), không bắt buộc với người lớn.
  DateTime? birthDate;
  Color color;

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'role': role.name,
        if (birthDate != null) 'birthDate': dateKey(birthDate!),
        'color': color.toARGB32(),
      };

  /// Dữ liệu cũ chỉ có hồ sơ con (không có 'role').
  factory FamilyMember.fromJson(Map<String, dynamic> j) => FamilyMember(
        id: j['id'] as String,
        name: j['name'] as String,
        role: FamilyRole.values.asNameMap()[j['role']] ?? FamilyRole.con,
        birthDate: j['birthDate'] == null ? null : parseDateKey(j['birthDate'] as String),
        color: Color(j['color'] as int),
      );
}

/// Mẫu ghi chú soạn sẵn.
const Map<String, List<String>> noteTemplates = {
  'Chuẩn bị Rằm, mùng 1': ['Hoa tươi', 'Trái cây', 'Hương, nến', 'Thay nước bàn thờ'],
  'Chuẩn bị Tết': ['Dọn dẹp nhà cửa', 'Mua bánh chưng, mứt', 'Hoa, cây cảnh', 'Lì xì', 'Mâm ngũ quả'],
  'Đám giỗ': ['Mời họ hàng', 'Đặt mâm cỗ', 'Hương, hoa, vàng mã', 'Chuẩn bị bàn ghế'],
  'Đi tiêm cho bé': ['Sổ tiêm chủng', 'Giấy khai sinh/CCCD bố mẹ', 'Bình sữa, tã', 'Theo dõi 30 phút sau tiêm'],
};
