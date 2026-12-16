import 'package:flutter_test/flutter_test.dart';
import 'package:lich_bloc/lunar/can_chi.dart';
import 'package:lich_bloc/lunar/lunar_calendar.dart';
import 'package:lich_bloc/sheet/sheet_data.dart';

void main() {
  test('Số ngày Julius', () {
    expect(jdFromDate(1, 1, 2000), 2451545);
    expect(jdToDate(2451545), DateTime(2000, 1, 1));
  });

  group('Tết Nguyên đán', () {
    final tet = {
      DateTime(2024, 2, 10): 2024,
      DateTime(2025, 1, 29): 2025,
      DateTime(2026, 2, 17): 2026,
      // Hai năm âm lịch Việt Nam lệch Trung Quốc (Trung Quốc: 20/2/1985, 18/2/2007).
      DateTime(1985, 1, 21): 1985,
      DateTime(2007, 2, 17): 2007,
    };
    tet.forEach((solar, year) {
      test('Tết $year là ${solar.day}/${solar.month}', () {
        final l = solarToLunar(solar);
        expect((l.day, l.month, l.year, l.isLeapMonth), (1, 1, year, false));
      });
    });
  });

  test('Tờ lịch bloc 18/4/2007 (ảnh mẫu)', () {
    final d = SheetData.forDate(DateTime(2007, 4, 18));
    expect(d.lunar, const LunarDate(day: 2, month: 3, year: 2007, isLeapMonth: false, monthLength: 30, julianDay: 0));
    expect(d.lunar.isFullMonth, isTrue); // THÁNG BA (Đ), 三月大
    expect(d.lunarYearLine, 'ĐINH HỢI');
    expect(d.dayCanChiLine, 'NGÀY NHÂM NGỌ');
    expect(d.monthCanChiLine, 'THÁNG GIÁP THÌN');
    expect(d.firstHourLine, 'GIỜ CANH TÝ');
    expect(d.weekdayVi, 'THỨ TƯ');
    expect(d.hanYearMonthLine, '丁亥年三月大');
    expect(d.hanMonthCanChi, '甲辰月');
    expect(d.hanDay, '初二');
    expect(d.hanDayCanChi, '壬午日庚子時');
    expect(d.weekdayHan, '星期三');
  });

  test('Hôm nay 16/12/2026', () {
    final d = SheetData.forDate(DateTime(2026, 12, 16));
    expect((d.lunar.day, d.lunar.month, d.lunar.year), (8, 11, 2026));
    expect(d.dayCanChiLine, 'NGÀY GIÁP TÝ');
    expect(d.monthCanChiLine, 'THÁNG CANH TÝ');
    expect(d.lunarYearLine, 'BÍNH NGỌ');
    expect(d.gioHoangDao, ['Tý', 'Sửu', 'Mão', 'Ngọ', 'Thân', 'Dậu']);
    expect(d.tietKhi, 'Đại tuyết');
  });

  group('Tháng nhuận', () {
    test('2023 nhuận tháng 2', () {
      expect(leapMonthOf(2023), 2);
      final l = solarToLunar(DateTime(2023, 3, 22));
      expect((l.day, l.month, l.isLeapMonth), (1, 2, true));
      expect(lunarToSolar(1, 2, 2023, isLeapMonth: true), DateTime(2023, 3, 22));
    });
    test('2025 nhuận tháng 6', () {
      expect(leapMonthOf(2025), 6);
      final l = solarToLunar(DateTime(2025, 7, 25));
      expect((l.day, l.month, l.isLeapMonth), (1, 6, true));
      expect(lunarToSolar(1, 6, 2025, isLeapMonth: true), DateTime(2025, 7, 25));
    });
    test('2026 không nhuận', () {
      expect(leapMonthOf(2026), isNull);
      expect(lunarToSolar(1, 6, 2026, isLeapMonth: true), isNull);
    });
  });

  test('Đổi qua lại dương -> âm -> dương cho mọi ngày 1950-2100', () {
    for (var d = DateTime.utc(1950, 1, 1); d.isBefore(DateTime.utc(2101, 1, 1)); d = d.add(const Duration(days: 1))) {
      final local = DateTime(d.year, d.month, d.day);
      final l = solarToLunar(local);
      expect(l.day, inInclusiveRange(1, 30));
      expect(l.monthLength, anyOf(29, 30));
      final back = lunarToSolar(l.day, l.month, l.year, isLeapMonth: l.isLeapMonth);
      expect(back, local, reason: 'âm ${l.toString()}');
    }
  });

  test('Can chi năm', () {
    expect(canChiOfYear(2026).vi, 'Bính Ngọ');
    expect(canChiOfYear(2025).vi, 'Ất Tỵ');
    expect(canChiOfYear(1984).vi, 'Giáp Tý');
  });
}
