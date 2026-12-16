import 'dart:io';
import 'dart:ui' show Color;

import 'package:flutter_test/flutter_test.dart';
import 'package:lich_bloc/data/app_store.dart';
import 'package:lich_bloc/data/models.dart';
import 'package:lich_bloc/data/recurrence.dart';
import 'package:lich_bloc/data/vaccine_schedule.dart';
import 'package:lich_bloc/lunar/lunar_calendar.dart';

EventItem ev(Repeat r, DateTime start, {int? lunarDay, int? lunarMonth, bool leap = false}) => EventItem(
      id: 'x',
      title: 't',
      kind: EventKind.personal,
      startDate: start,
      repeat: r,
      lunarDay: lunarDay,
      lunarMonth: lunarMonth,
      lunarLeap: leap,
    );

List<DateTime> dates(EventItem e, DateTime from, DateTime to) =>
    occurrencesBetween([e], from, to).map((o) => o.date).toList();

void main() {
  test('Giỗ hằng năm theo âm: 12/3 âm', () {
    final e = ev(Repeat.yearlyLunar, DateTime(2024, 4, 20), lunarDay: 12, lunarMonth: 3);
    final got = dates(e, DateTime(2024, 1, 1), DateTime(2027, 12, 31));
    expect(got, [
      lunarToSolar(12, 3, 2024),
      lunarToSolar(12, 3, 2025),
      lunarToSolar(12, 3, 2026),
      lunarToSolar(12, 3, 2027),
    ]);
  });

  test('Giỗ tháng 2 âm: năm 2023 (nhuận tháng 2) chỉ nhắc tháng thường', () {
    final e = ev(Repeat.yearlyLunar, DateTime(2020, 1, 1), lunarDay: 10, lunarMonth: 2);
    final got = dates(e, DateTime(2023, 1, 1), DateTime(2023, 12, 31));
    expect(got, [lunarToSolar(10, 2, 2023)]);
  });

  test('Sự kiện gốc trong tháng nhuận: năm có nhuận dùng nhuận, năm không thì tháng thường', () {
    final e = ev(Repeat.yearlyLunar, DateTime(2023, 3, 31), lunarDay: 10, lunarMonth: 2, leap: true);
    expect(dates(e, DateTime(2023, 1, 1), DateTime(2023, 12, 31)), [lunarToSolar(10, 2, 2023, isLeapMonth: true)]);
    expect(dates(e, DateTime(2024, 1, 1), DateTime(2024, 12, 31)), [lunarToSolar(10, 2, 2024)]);
  });

  test('Mùng 1 và Rằm hằng tháng, có cả tháng nhuận', () {
    final m1 = ev(Repeat.monthlyLunar, DateTime(2025, 1, 1), lunarDay: 1);
    final got = dates(m1, DateTime(2025, 1, 1), DateTime(2025, 12, 31));
    // Năm dương 2025 có 13 lần sóc rơi vào mùng 1 (gồm tháng 6 nhuận).
    expect(got, contains(DateTime(2025, 7, 25))); // 1/6 nhuận
    for (final d in got) {
      expect(solarToLunar(d).day, 1);
    }
  });

  test('Ngày 30 âm trong tháng thiếu thì nhắc ngày 29', () {
    final e = ev(Repeat.monthlyLunar, DateTime(2026, 1, 1), lunarDay: 30);
    final got = dates(e, DateTime(2026, 1, 1), DateTime(2026, 12, 31));
    expect(got.length, greaterThanOrEqualTo(12));
    for (final d in got) {
      final l = solarToLunar(d);
      expect(l.day == 30 || (l.day == 29 && l.monthLength == 29), isTrue);
    }
  });

  test('Hằng tháng dương ngày 31 dùng ngày cuối tháng; 29/2 hằng năm', () {
    final m = ev(Repeat.monthlySolar, DateTime(2026, 1, 31));
    expect(dates(m, DateTime(2026, 2, 1), DateTime(2026, 4, 30)),
        [DateTime(2026, 2, 28), DateTime(2026, 3, 31), DateTime(2026, 4, 30)]);
    final y = ev(Repeat.yearlySolar, DateTime(2024, 2, 29));
    expect(dates(y, DateTime(2025, 1, 1), DateTime(2025, 12, 31)), [DateTime(2025, 2, 28)]);
  });

  test('Không có lần nào trước ngày bắt đầu', () {
    final e = ev(Repeat.weekly, DateTime(2026, 12, 16));
    expect(dates(e, DateTime(2026, 12, 1), DateTime(2026, 12, 31)),
        [DateTime(2026, 12, 16), DateTime(2026, 12, 23), DateTime(2026, 12, 30)]);
  });

  test('Lịch tiêm tạo từ ngày sinh', () {
    final child = FamilyMember(id: 'c', name: 'An', birthDate: DateTime(2026, 10, 1), color: const Color(0xFF000000));
    var n = 0;
    final list = vaccineEventsFor(child, () => '${n++}', today: DateTime(2026, 12, 16));
    expect(list.length, tcmrSchedule.length);
    final fiveInOne = list.firstWhere((e) => e.title.contains('5 trong 1 (DPT-VGB-Hib) mũi 1'));
    expect(fiveInOne.startDate, DateTime(2026, 12, 1));
    expect(fiveInOne.done, isTrue); // đã qua ngày
    expect(list.firstWhere((e) => e.title.contains('mũi 2')).done, isFalse);
  });

  test('Kho dữ liệu lưu và đọc lại', () async {
    final dir = await Directory.systemTemp.createTemp('lich_bloc_test');
    final file = File('${dir.path}/data.json');
    final store = await AppStore.load(file: file);
    await store.addMung1RamReminders();
    await store.saveNote(DayNote(date: DateTime(2026, 12, 16), text: 'Mua hoa', items: [ChecklistItem('Hương')]));
    await store.addMember(
        FamilyMember(id: 'c1', name: 'An', birthDate: DateTime(2026, 1, 1), color: const Color(0xFF123456)));

    final again = await AppStore.load(file: file);
    expect(again.events.where((e) => e.repeat == Repeat.monthlyLunar).length, 2);
    expect(again.noteFor(DateTime(2026, 12, 16)).items.single.text, 'Hương');
    expect(again.members.single.color, const Color(0xFF123456));
    expect(again.events.where((e) => e.kind == EventKind.vaccine).length, tcmrSchedule.length);
    await dir.delete(recursive: true);
  });
}
