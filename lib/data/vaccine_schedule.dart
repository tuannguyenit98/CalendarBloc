// Lịch tiêm chủng mở rộng (TCMR) cho trẻ dưới 2 tuổi, dùng để tự tạo nhắc tiêm
// từ ngày sinh. ĐÂY LÀ LỊCH THAM KHẢO: lịch thực tế theo hướng dẫn của trạm y tế
// và có thể thay đổi; người dùng sửa, xóa hoặc thêm mũi dịch vụ được trong app.

import 'models.dart';

class VaccineDose {
  const VaccineDose(this.name, {this.days = 0, this.months = 0});
  final String name;

  /// Tuổi tiêm: số tháng + số ngày sau ngày sinh.
  final int months;
  final int days;

  DateTime dueDate(DateTime birth) => DateTime(birth.year, birth.month + months, birth.day + days);
}

const List<VaccineDose> tcmrSchedule = [
  VaccineDose('Viêm gan B sơ sinh', days: 0),
  VaccineDose('Lao (BCG)', days: 7),
  VaccineDose('5 trong 1 (DPT-VGB-Hib) mũi 1', months: 2),
  VaccineDose('Bại liệt uống (OPV) lần 1', months: 2),
  VaccineDose('5 trong 1 mũi 2', months: 3),
  VaccineDose('Bại liệt uống lần 2', months: 3),
  VaccineDose('5 trong 1 mũi 3', months: 4),
  VaccineDose('Bại liệt uống lần 3', months: 4),
  VaccineDose('Bại liệt tiêm (IPV) mũi 1', months: 5),
  VaccineDose('Sởi mũi 1', months: 9),
  VaccineDose('Bại liệt tiêm (IPV) mũi 2', months: 9),
  VaccineDose('Viêm não Nhật Bản mũi 1', months: 12),
  VaccineDose('Viêm não Nhật Bản mũi 2', months: 12, days: 14),
  VaccineDose('Sởi - Rubella (MR)', months: 18),
  VaccineDose('Bạch hầu - Ho gà - Uốn ván (DPT) mũi 4', months: 18),
  VaccineDose('Viêm não Nhật Bản mũi 3', months: 24, days: 14),
];

/// Tạo các nhắc tiêm cho một bé. Mũi đã qua ngày (trẻ lớn) được đánh dấu là
/// đã tiêm để không nhắc dồn; bố mẹ bỏ đánh dấu nếu bé chưa tiêm.
/// [child] phải có ngày sinh.
List<EventItem> vaccineEventsFor(FamilyMember child, String Function() newId, {DateTime? today}) {
  final birth = child.birthDate;
  if (birth == null) throw ArgumentError('Cần ngày sinh của bé để tạo lịch tiêm');
  final now = dateOnly(today ?? DateTime.now());
  return [
    for (final dose in tcmrSchedule)
      EventItem(
        id: newId(),
        title: '${child.name}: ${dose.name}',
        kind: EventKind.vaccine,
        memberId: child.id,
        startDate: dose.dueDate(birth),
        minutes: 8 * 60,
        remindBefore: const [1440, 60],
        sound: ReminderSound.chuongGio,
        done: dose.dueDate(birth).isBefore(now),
        note: 'Lịch tham khảo theo chương trình Tiêm chủng mở rộng. Hỏi lại trạm y tế để có ngày chính xác.',
      ),
  ];
}
