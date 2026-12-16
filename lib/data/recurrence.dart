// Tính các ngày một sự kiện xảy ra, kể cả lặp theo âm lịch.
//
// Quy ước:
//  - Lặp theo âm mà ngày là 30 nhưng tháng đó thiếu (29 ngày): nhắc vào ngày 29.
//  - Hằng năm theo âm: dùng tháng thường. Nếu sự kiện gốc rơi vào tháng nhuận thì
//    năm nào có tháng nhuận đó dùng tháng nhuận, năm không có dùng tháng thường.
//  - Hằng tháng theo âm (mùng 1, Rằm): có cả trong tháng nhuận.
//  - Hằng tháng/năm theo dương mà ngày không tồn tại (31/4, 29/2): dùng ngày cuối tháng.

import '../lunar/lunar_calendar.dart';
import 'models.dart';

/// Thông tin một ngày, tính sẵn phần âm lịch để dùng cho nhiều sự kiện.
class DayInfo {
  DayInfo(this.date) : lunar = solarToLunar(date);
  final DateTime date;
  final LunarDate lunar;
}

class Occurrence {
  Occurrence(this.event, this.date);
  final EventItem event;
  final DateTime date;

  /// Thời điểm diễn ra (cả ngày = 7:00).
  DateTime get at => date.add(Duration(minutes: event.minutes ?? EventItem.allDayRemindMinutes));
}

int _daysInMonth(int y, int m) => DateTime(y, m + 1, 0).day;

final Map<int, int?> _leapCache = {};
int? _leapOf(int lunarYear) => _leapCache.putIfAbsent(lunarYear, () => leapMonthOf(lunarYear));

bool _lunarDayMatches(int wantDay, LunarDate l) =>
    l.day == wantDay || (wantDay == 30 && l.monthLength == 29 && l.day == 29);

/// Sự kiện [e] có xảy ra vào ngày [d] không.
bool occursOn(EventItem e, DayInfo d) {
  final date = d.date;
  final start = dateOnly(e.startDate);
  if (date.isBefore(start)) return false;
  switch (e.repeat) {
    case Repeat.none:
      return date == start;
    case Repeat.daily:
      return true;
    case Repeat.weekly:
      return date.weekday == start.weekday;
    case Repeat.monthlySolar:
      final want = start.day.clamp(1, _daysInMonth(date.year, date.month));
      return date.day == want;
    case Repeat.yearlySolar:
      if (date.month != start.month) return false;
      return date.day == start.day.clamp(1, _daysInMonth(date.year, date.month));
    case Repeat.monthlyLunar:
      final want = e.lunarDay ?? solarToLunar(start).day;
      return _lunarDayMatches(want, d.lunar);
    case Repeat.yearlyLunar:
      final origin = (e.lunarDay == null || e.lunarMonth == null) ? solarToLunar(start) : null;
      final wantDay = e.lunarDay ?? origin!.day;
      final wantMonth = e.lunarMonth ?? origin!.month;
      final wantLeap = e.lunarDay == null ? origin!.isLeapMonth : e.lunarLeap;
      final l = d.lunar;
      if (l.month != wantMonth) return false;
      final useLeap = wantLeap && _leapOf(l.year) == wantMonth;
      if (l.isLeapMonth != useLeap) return false;
      return _lunarDayMatches(wantDay, l);
  }
}

/// Mọi lần xảy ra của [events] trong khoảng [from]..[to] (tính cả hai đầu),
/// sắp theo thời điểm.
List<Occurrence> occurrencesBetween(Iterable<EventItem> events, DateTime from, DateTime to) {
  final result = <Occurrence>[];
  final list = events.toList();
  if (list.isEmpty) return result;
  for (var d = dateOnly(from); !d.isAfter(dateOnly(to)); d = DateTime(d.year, d.month, d.day + 1)) {
    final info = DayInfo(d);
    for (final e in list) {
      if (occursOn(e, info)) result.add(Occurrence(e, d));
    }
  }
  result.sort((a, b) => a.at.compareTo(b.at));
  return result;
}

List<Occurrence> occurrencesOn(Iterable<EventItem> events, DateTime day) => occurrencesBetween(events, day, day);
