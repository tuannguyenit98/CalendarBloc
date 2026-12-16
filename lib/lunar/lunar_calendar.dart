// Âm lịch Việt Nam theo thuật toán của Hồ Ngọc Đức, múi giờ UTC+7.
// Tham khảo: https://www.informatik.uni-leipzig.de/~duc/amlich/calrules.html
//
// Lưu ý: KHÔNG dùng thư viện âm lịch Trung Quốc (UTC+8) vì một số năm
// lệch với âm lịch Việt Nam (ví dụ Tết 1985, Tết 2007).

import 'dart:math' as math;

/// Múi giờ mặc định của Việt Nam.
const double vietnamTimeZone = 7.0;

/// Một ngày âm lịch.
class LunarDate {
  const LunarDate({
    required this.day,
    required this.month,
    required this.year,
    required this.isLeapMonth,
    required this.monthLength,
    required this.julianDay,
  });

  final int day;
  final int month;
  final int year;
  final bool isLeapMonth;

  /// Số ngày của tháng âm này: 30 là tháng đủ (Đ), 29 là tháng thiếu (T).
  final int monthLength;

  /// Số ngày Julius của ngày dương tương ứng.
  final int julianDay;

  bool get isFullMonth => monthLength == 30;

  @override
  String toString() =>
      '$day/$month${isLeapMonth ? ' nhuận' : ''}/$year (${isFullMonth ? 'Đ' : 'T'})';

  @override
  bool operator ==(Object other) =>
      other is LunarDate &&
      other.day == day &&
      other.month == month &&
      other.year == year &&
      other.isLeapMonth == isLeapMonth;

  @override
  int get hashCode => Object.hash(day, month, year, isLeapMonth);
}

int _floor(num x) => x.floor();

/// Số ngày Julius của một ngày dương lịch.
int jdFromDate(int dd, int mm, int yy) {
  final a = _floor((14 - mm) / 12);
  final y = yy + 4800 - a;
  final m = mm + 12 * a - 3;
  var jd = dd +
      _floor((153 * m + 2) / 5) +
      365 * y +
      _floor(y / 4) -
      _floor(y / 100) +
      _floor(y / 400) -
      32045;
  if (jd < 2299161) {
    jd = dd + _floor((153 * m + 2) / 5) + 365 * y + _floor(y / 4) - 32083;
  }
  return jd;
}

/// Đổi số ngày Julius ra ngày dương lịch.
DateTime jdToDate(int jd) {
  int b;
  int c;
  if (jd > 2299160) {
    final a = jd + 32044;
    b = _floor((4 * a + 3) / 146097);
    c = a - _floor((b * 146097) / 4);
  } else {
    b = 0;
    c = jd + 32082;
  }
  final d = _floor((4 * c + 3) / 1461);
  final e = c - _floor((1461 * d) / 4);
  final m = _floor((5 * e + 2) / 153);
  final day = e - _floor((153 * m + 2) / 5) + 1;
  final month = m + 3 - 12 * _floor(m / 10);
  final year = b * 100 + d - 4800 + _floor(m / 10);
  return DateTime(year, month, day);
}

/// Thời điểm (ngày Julius, có phần lẻ) của lần sóc thứ k tính từ 1/1/1900.
double _newMoon(int k) {
  final t = k / 1236.85;
  final t2 = t * t;
  final t3 = t2 * t;
  const dr = math.pi / 180;
  var jd1 = 2415020.75933 + 29.53058868 * k + 0.0001178 * t2 - 0.000000155 * t3;
  jd1 += 0.00033 * math.sin((166.56 + 132.87 * t - 0.009173 * t2) * dr);
  final m = 359.2242 + 29.10535608 * k - 0.0000333 * t2 - 0.00000347 * t3;
  final mpr = 306.0253 + 385.81691806 * k + 0.0107306 * t2 + 0.00001236 * t3;
  final f = 21.2964 + 390.67050646 * k - 0.0016528 * t2 - 0.00000239 * t3;
  var c1 = (0.1734 - 0.000393 * t) * math.sin(m * dr) + 0.0021 * math.sin(2 * dr * m);
  c1 = c1 - 0.4068 * math.sin(mpr * dr) + 0.0161 * math.sin(dr * 2 * mpr);
  c1 = c1 - 0.0004 * math.sin(dr * 3 * mpr);
  c1 = c1 + 0.0104 * math.sin(dr * 2 * f) - 0.0051 * math.sin(dr * (m + mpr));
  c1 = c1 - 0.0074 * math.sin(dr * (m - mpr)) + 0.0004 * math.sin(dr * (2 * f + m));
  c1 = c1 - 0.0004 * math.sin(dr * (2 * f - m)) - 0.0006 * math.sin(dr * (2 * f + mpr));
  c1 = c1 + 0.0010 * math.sin(dr * (2 * f - mpr)) + 0.0005 * math.sin(dr * (2 * mpr + m));
  final double deltaT;
  if (t < -11) {
    deltaT = 0.001 + 0.000839 * t + 0.0002261 * t2 - 0.00000845 * t3 - 0.000000081 * t * t3;
  } else {
    deltaT = -0.000278 + 0.000265 * t + 0.000262 * t2;
  }
  return jd1 + c1 - deltaT;
}

/// Kinh độ mặt trời (radian, 0..2π) tại thời điểm ngày Julius [jdn].
double sunLongitudeRad(double jdn) {
  final t = (jdn - 2451545.0) / 36525;
  final t2 = t * t;
  const dr = math.pi / 180;
  final m = 357.52910 + 35999.05030 * t - 0.0001559 * t2 - 0.00000048 * t * t2;
  final l0 = 280.46645 + 36000.76983 * t + 0.0003032 * t2;
  var dl = (1.914600 - 0.004817 * t - 0.000014 * t2) * math.sin(dr * m);
  dl = dl + (0.019993 - 0.000101 * t) * math.sin(dr * 2 * m) + 0.000290 * math.sin(dr * 3 * m);
  var l = (l0 + dl) * dr;
  l = l - math.pi * 2 * _floor(l / (math.pi * 2));
  return l;
}

/// Cung hoàng đạo (0..11) của mặt trời lúc 0h ngày [dayNumber] giờ địa phương.
int _sunLongitudeSector(int dayNumber, double tz) =>
    _floor(sunLongitudeRad(dayNumber - 0.5 - tz / 24) / math.pi * 6);

int _newMoonDay(int k, double tz) => _floor(_newMoon(k) + 0.5 + tz / 24);

/// Ngày bắt đầu tháng 11 âm lịch (tháng chứa Đông chí) của năm [yy].
int _lunarMonth11(int yy, double tz) {
  final off = jdFromDate(31, 12, yy) - 2415021;
  final k = _floor(off / 29.530588853);
  var nm = _newMoonDay(k, tz);
  if (_sunLongitudeSector(nm, tz) >= 9) {
    nm = _newMoonDay(k - 1, tz);
  }
  return nm;
}

/// Vị trí tháng nhuận tính từ tháng 11 âm lịch [a11].
int _leapMonthOffset(int a11, double tz) {
  final k = _floor((a11 - 2415021.076998695) / 29.530588853 + 0.5);
  var last = 0;
  var i = 1;
  var arc = _sunLongitudeSector(_newMoonDay(k + i, tz), tz);
  do {
    last = arc;
    i++;
    arc = _sunLongitudeSector(_newMoonDay(k + i, tz), tz);
  } while (arc != last && i < 14);
  return i - 1;
}

/// Đổi ngày dương lịch sang âm lịch.
LunarDate solarToLunar(DateTime date, {double timeZone = vietnamTimeZone}) {
  final dd = date.day, mm = date.month, yy = date.year;
  final dayNumber = jdFromDate(dd, mm, yy);
  final k = _floor((dayNumber - 2415021.076998695) / 29.530588853);
  // Tìm kỳ sóc gần nhất không sau ngày cần đổi. Bản gốc chỉ thử k+1 rồi k,
  // nhưng vài ngày hiếm (ví dụ 7/5/2054, 9/4/2062) cần lùi thêm một kỳ.
  var kStart = k + 1;
  var monthStart = _newMoonDay(kStart, timeZone);
  while (monthStart > dayNumber) {
    kStart--;
    monthStart = _newMoonDay(kStart, timeZone);
  }
  while (_newMoonDay(kStart + 1, timeZone) <= dayNumber) {
    kStart++;
    monthStart = _newMoonDay(kStart, timeZone);
  }
  final nextMonthStart = _newMoonDay(kStart + 1, timeZone);

  var a11 = _lunarMonth11(yy, timeZone);
  var b11 = a11;
  int lunarYear;
  if (a11 >= monthStart) {
    lunarYear = yy;
    a11 = _lunarMonth11(yy - 1, timeZone);
  } else {
    lunarYear = yy + 1;
    b11 = _lunarMonth11(yy + 1, timeZone);
  }
  final lunarDay = dayNumber - monthStart + 1;
  final diff = _floor((monthStart - a11) / 29);
  var isLeap = false;
  var lunarMonth = diff + 11;
  if (b11 - a11 > 365) {
    final leapDiff = _leapMonthOffset(a11, timeZone);
    if (diff >= leapDiff) {
      lunarMonth = diff + 10;
      if (diff == leapDiff) isLeap = true;
    }
  }
  if (lunarMonth > 12) lunarMonth -= 12;
  if (lunarMonth >= 11 && diff < 4) lunarYear -= 1;

  return LunarDate(
    day: lunarDay,
    month: lunarMonth,
    year: lunarYear,
    isLeapMonth: isLeap,
    monthLength: nextMonthStart - monthStart,
    julianDay: dayNumber,
  );
}

/// Đổi ngày âm lịch sang dương lịch. Trả về null nếu ngày không tồn tại
/// (ví dụ tháng nhuận không có trong năm đó).
DateTime? lunarToSolar(
  int lunarDay,
  int lunarMonth,
  int lunarYear, {
  bool isLeapMonth = false,
  double timeZone = vietnamTimeZone,
}) {
  int a11;
  int b11;
  if (lunarMonth < 11) {
    a11 = _lunarMonth11(lunarYear - 1, timeZone);
    b11 = _lunarMonth11(lunarYear, timeZone);
  } else {
    a11 = _lunarMonth11(lunarYear, timeZone);
    b11 = _lunarMonth11(lunarYear + 1, timeZone);
  }
  final k = _floor(0.5 + (a11 - 2415021.076998695) / 29.530588853);
  var off = lunarMonth - 11;
  if (off < 0) off += 12;
  if (b11 - a11 > 365) {
    final leapOff = _leapMonthOffset(a11, timeZone);
    var leapMonth = leapOff - 2;
    if (leapMonth <= 0) leapMonth += 12;
    if (isLeapMonth && lunarMonth != leapMonth) return null;
    if (isLeapMonth || off >= leapOff) off += 1;
  } else if (isLeapMonth) {
    return null;
  }
  final monthStart = _newMoonDay(k + off, timeZone);
  return jdToDate(monthStart + lunarDay - 1);
}

/// Tháng nhuận của năm âm lịch [lunarYear] (1..12), hoặc null nếu không nhuận.
int? leapMonthOf(int lunarYear, {double timeZone = vietnamTimeZone}) {
  // Tháng 1..10 nằm giữa tháng 11 năm trước và tháng 11 năm nay.
  final a11 = _lunarMonth11(lunarYear - 1, timeZone);
  final b11 = _lunarMonth11(lunarYear, timeZone);
  if (b11 - a11 > 365) {
    final m = _leapMonthOffset(a11, timeZone) - 2;
    if (m >= 1 && m <= 10) return m;
  }
  // Tháng 11, 12 nằm sau tháng 11 năm nay.
  final c11 = _lunarMonth11(lunarYear + 1, timeZone);
  if (c11 - b11 > 365) {
    final off = _leapMonthOffset(b11, timeZone);
    if (off == 1) return 11;
    if (off == 2) return 12;
  }
  return null;
}
