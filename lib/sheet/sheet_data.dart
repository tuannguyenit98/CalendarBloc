// Toàn bộ chữ và số in trên một tờ lịch, tính sẵn từ một ngày dương.

import '../lunar/can_chi.dart';
import '../lunar/lunar_calendar.dart';
import 'quotes.dart';

const List<String> _solarMonthVi = [
  'THÁNG MỘT', 'THÁNG HAI', 'THÁNG BA', 'THÁNG TƯ', 'THÁNG NĂM', 'THÁNG SÁU', //
  'THÁNG BẢY', 'THÁNG TÁM', 'THÁNG CHÍN', 'THÁNG MƯỜI', 'THÁNG MƯỜI MỘT', 'THÁNG MƯỜI HAI',
];

const List<String> _solarMonthEn = [
  'JANUARY', 'FEBRUARY', 'MARCH', 'APRIL', 'MAY', 'JUNE', //
  'JULY', 'AUGUST', 'SEPTEMBER', 'OCTOBER', 'NOVEMBER', 'DECEMBER',
];

const List<String> _lunarMonthVi = [
  'GIÊNG', 'HAI', 'BA', 'TƯ', 'NĂM', 'SÁU', //
  'BẢY', 'TÁM', 'CHÍN', 'MƯỜI', 'MƯỜI MỘT', 'CHẠP',
];

// DateTime.weekday: 1 = thứ hai ... 7 = chủ nhật.
const List<String> _weekdayVi = ['THỨ HAI', 'THỨ BA', 'THỨ TƯ', 'THỨ NĂM', 'THỨ SÁU', 'THỨ BẢY', 'CHỦ NHẬT'];
const List<String> _weekdayEn = ['MONDAY', 'TUESDAY', 'WEDNESDAY', 'THURSDAY', 'FRIDAY', 'SATURDAY', 'SUNDAY'];
const List<String> _weekdayHan = ['星期一', '星期二', '星期三', '星期四', '星期五', '星期六', '星期日'];

const List<String> _hanDigits = ['', '一', '二', '三', '四', '五', '六', '七', '八', '九', '十'];

String _hanMonth(int m) => switch (m) {
      1 => '正',
      11 => '十一',
      12 => '十二',
      _ => _hanDigits[m],
    };

String _hanDay(int d) {
  if (d <= 10) return '初${_hanDigits[d]}';
  if (d < 20) return '十${_hanDigits[d - 10]}';
  if (d == 20) return '二十';
  if (d < 30) return '廿${_hanDigits[d - 20]}';
  return '三十';
}

/// Ngày lễ dương lịch nghỉ chính thức (in mực đỏ).
const Map<(int, int), String> _solarHolidays = {
  (1, 1): 'Tết Dương lịch',
  (30, 4): 'Ngày Giải phóng miền Nam',
  (1, 5): 'Quốc tế Lao động',
  (2, 9): 'Quốc khánh',
};

/// Ngày lễ âm lịch (in mực đỏ nếu là ngày nghỉ).
const Map<(int, int), (String, bool)> _lunarHolidays = {
  (1, 1): ('Tết Nguyên đán', true),
  (2, 1): ('Mùng 2 Tết', true),
  (3, 1): ('Mùng 3 Tết', true),
  (15, 1): ('Rằm tháng Giêng', false),
  (10, 3): ('Giỗ Tổ Hùng Vương', true),
  (15, 4): ('Lễ Phật đản', false),
  (5, 5): ('Tết Đoan ngọ', false),
  (15, 7): ('Vu Lan', false),
  (15, 8): ('Tết Trung thu', false),
  (23, 12): ('Ông Công ông Táo', false),
};

class SheetData {
  SheetData._({
    required this.date,
    required this.lunar,
    required this.monthVi,
    required this.monthEn,
    required this.weekdayVi,
    required this.weekdayEn,
    required this.lunarMonthLine,
    required this.lunarYearLine,
    required this.firstHourLine,
    required this.dayCanChiLine,
    required this.monthCanChiLine,
    required this.weekdayHan,
    required this.hanYearMonthLine,
    required this.hanMonthCanChi,
    required this.hanDay,
    required this.hanDayCanChi,
    required this.gioHoangDao,
    required this.tietKhi,
    required this.holiday,
    required this.isRedDay,
    required this.quote,
    required this.reminders,
  });

  /// [reminders]: các dòng nhắc nhở của gia đình trong ngày, in lên tờ lịch.
  factory SheetData.forDate(DateTime date, {List<String> reminders = const []}) {
    final d = DateTime(date.year, date.month, date.day);
    final lunar = solarToLunar(d);
    final jd = lunar.julianDay;
    final dayCc = canChiOfDay(jd);
    final monthCc = canChiOfMonth(lunar.month, lunar.year);
    final yearCc = canChiOfYear(lunar.year);
    final hourCc = canChiOfFirstHour(jd);

    final solarHoliday = _solarHolidays[(d.day, d.month)];
    final lunarHoliday = lunar.isLeapMonth ? null : _lunarHolidays[(lunar.day, lunar.month)];
    final holidayOff = solarHoliday != null || (lunarHoliday?.$2 ?? false);

    final leap = lunar.isLeapMonth ? ' NHUẬN' : '';
    final hanLeap = lunar.isLeapMonth ? '閏' : '';

    return SheetData._(
      date: d,
      lunar: lunar,
      monthVi: _solarMonthVi[d.month - 1],
      monthEn: _solarMonthEn[d.month - 1],
      weekdayVi: _weekdayVi[d.weekday - 1],
      weekdayEn: _weekdayEn[d.weekday - 1],
      lunarMonthLine: 'THÁNG ${_lunarMonthVi[lunar.month - 1]}$leap (${lunar.isFullMonth ? 'Đ' : 'T'})',
      lunarYearLine: yearCc.vi.toUpperCase(),
      firstHourLine: 'GIỜ ${hourCc.vi.toUpperCase()}',
      dayCanChiLine: 'NGÀY ${dayCc.vi.toUpperCase()}',
      monthCanChiLine: 'THÁNG ${monthCc.vi.toUpperCase()}',
      weekdayHan: _weekdayHan[d.weekday - 1],
      hanYearMonthLine:
          '${yearCc.han}年$hanLeap${_hanMonth(lunar.month)}月${lunar.isFullMonth ? '大' : '小'}',
      hanMonthCanChi: '${monthCc.han}月',
      hanDay: _hanDay(lunar.day),
      hanDayCanChi: '${dayCc.han}日${hourCc.han}時',
      gioHoangDao: gioHoangDaoOfDay(jd),
      tietKhi: tietKhiOfDay(jd),
      holiday: solarHoliday ?? lunarHoliday?.$1,
      isRedDay: d.weekday == DateTime.sunday || holidayOff,
      quote: quoteForDate(d),
      reminders: reminders,
    );
  }

  final DateTime date;
  final LunarDate lunar;
  final String monthVi;
  final String monthEn;
  final String weekdayVi;
  final String weekdayEn;
  final String lunarMonthLine;
  final String lunarYearLine;
  final String firstHourLine;
  final String dayCanChiLine;
  final String monthCanChiLine;
  final String weekdayHan;
  final String hanYearMonthLine;
  final String hanMonthCanChi;
  final String hanDay;
  final String hanDayCanChi;
  final List<String> gioHoangDao;
  final String tietKhi;

  /// Tên ngày lễ (dương hoặc âm) nếu có.
  final String? holiday;

  /// Chủ nhật hoặc ngày lễ nghỉ: in mực đỏ.
  final bool isRedDay;
  final Quote quote;
  final List<String> reminders;
}
