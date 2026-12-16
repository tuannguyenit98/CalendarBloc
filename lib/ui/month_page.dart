// Lịch tháng: ngày dương to, ngày âm nhỏ, chấm màu cho ngày có việc.

import 'package:flutter/material.dart';

import '../data/models.dart';
import '../data/recurrence.dart';
import '../lunar/can_chi.dart';
import '../lunar/lunar_calendar.dart';
import 'app_sync.dart';
import 'day_page.dart';

const _ink = Color(0xFFC8471F);
const _red = Color(0xFFB0221B);

class MonthPage extends StatefulWidget {
  const MonthPage({super.key});

  @override
  State<MonthPage> createState() => _MonthPageState();
}

class _MonthPageState extends State<MonthPage> {
  DateTime _month = DateTime(DateTime.now().year, DateTime.now().month);

  void _shift(int delta) => setState(() => _month = DateTime(_month.year, _month.month + delta));

  @override
  Widget build(BuildContext context) {
    final store = StoreScope.of(context);
    final first = _month;
    final lead = first.weekday - 1; // tuần bắt đầu từ thứ hai
    final gridStart = DateTime(first.year, first.month, 1 - lead);
    final days = [for (var i = 0; i < 42; i++) DateTime(gridStart.year, gridStart.month, gridStart.day + i)];
    final occ = occurrencesBetween(store.events, days.first, days.last);
    final byDay = <DateTime, List<Occurrence>>{};
    for (final o in occ) {
      byDay.putIfAbsent(o.date, () => []).add(o);
    }
    final today = dateOnly(DateTime.now());
    final midLunar = solarToLunar(DateTime(first.year, first.month, 15));

    return Scaffold(
      appBar: AppBar(
        title: Text('Tháng ${first.month}/${first.year}'),
        actions: [
          IconButton(onPressed: () => _shift(-1), icon: const Icon(Icons.chevron_left), tooltip: 'Tháng trước'),
          TextButton(
            onPressed: () => setState(() => _month = DateTime(today.year, today.month)),
            child: const Text('Hôm nay'),
          ),
          IconButton(onPressed: () => _shift(1), icon: const Icon(Icons.chevron_right), tooltip: 'Tháng sau'),
          PopupMenuButton<String>(
            onSelected: (v) async {
              if (v == 'mung1ram') {
                await store.addMung1RamReminders();
                if (context.mounted) {
                  ScaffoldMessenger.of(context)
                      .showSnackBar(const SnackBar(content: Text('Đã thêm nhắc Mùng 1 và Rằm hằng tháng')));
                }
              }
            },
            itemBuilder: (_) => const [PopupMenuItem(value: 'mung1ram', child: Text('Thêm nhắc Mùng 1 và Rằm'))],
          ),
        ],
      ),
      body: GestureDetector(
        onHorizontalDragEnd: (d) {
          final v = d.primaryVelocity ?? 0;
          if (v < -200) _shift(1);
          if (v > 200) _shift(-1);
        },
        child: ListView(
          padding: const EdgeInsets.fromLTRB(8, 0, 8, 24),
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(8, 0, 8, 8),
              child: Text(
                'Năm ${canChiOfYear(midLunar.year).vi} · tháng ${midLunar.month} âm lịch',
                style: Theme.of(context).textTheme.bodyMedium,
              ),
            ),
            Row(
              children: [
                for (final (i, w) in const ['T2', 'T3', 'T4', 'T5', 'T6', 'T7', 'CN'].indexed)
                  Expanded(
                    child: Center(
                      child: Text(w,
                          style: TextStyle(fontWeight: FontWeight.w600, color: i == 6 ? _red : null)),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 4),
            GridView.count(
              crossAxisCount: 7,
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              childAspectRatio: 0.78,
              children: [
                for (final d in days)
                  _DayCell(
                    day: d,
                    inMonth: d.month == first.month,
                    isToday: d == today,
                    occurrences: byDay[d] ?? const [],
                    colorFor: (o) => store.memberById(o.event.memberId)?.color ?? _ink,
                  ),
              ],
            ),
            const SizedBox(height: 16),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 8),
              child: _UpcomingList(from: today),
            ),
          ],
        ),
      ),
    );
  }
}

class _DayCell extends StatelessWidget {
  const _DayCell({
    required this.day,
    required this.inMonth,
    required this.isToday,
    required this.occurrences,
    required this.colorFor,
  });

  final DateTime day;
  final bool inMonth;
  final bool isToday;
  final List<Occurrence> occurrences;
  final Color Function(Occurrence) colorFor;

  @override
  Widget build(BuildContext context) {
    final l = solarToLunar(day);
    final sunday = day.weekday == DateTime.sunday;
    final lunarText = l.day == 1 ? '${l.day}/${l.month}${l.isLeapMonth ? 'n' : ''}' : '${l.day}';
    final special = l.day == 1 || l.day == 15;
    return Opacity(
      opacity: inMonth ? 1 : 0.35,
      child: InkWell(
        borderRadius: BorderRadius.circular(8),
        onTap: () => openDayPage(context, day),
        child: Container(
          margin: const EdgeInsets.all(2),
          decoration: BoxDecoration(
            color: isToday ? _ink.withValues(alpha: 0.12) : null,
            border: isToday ? Border.all(color: _ink, width: 1.5) : null,
            borderRadius: BorderRadius.circular(8),
          ),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Text('${day.day}',
                  style: TextStyle(fontSize: 18, fontWeight: FontWeight.w600, color: sunday ? _red : null)),
              Text(lunarText,
                  style: TextStyle(
                    fontSize: 11,
                    color: special ? _ink : Theme.of(context).textTheme.bodySmall?.color,
                    fontWeight: special ? FontWeight.w700 : FontWeight.w400,
                  )),
              const SizedBox(height: 2),
              SizedBox(
                height: 6,
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    for (final o in occurrences.take(3))
                      Container(
                        width: 5,
                        height: 5,
                        margin: const EdgeInsets.symmetric(horizontal: 1),
                        decoration: BoxDecoration(color: colorFor(o), shape: BoxShape.circle),
                      ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Việc trong 14 ngày tới.
class _UpcomingList extends StatelessWidget {
  const _UpcomingList({required this.from});
  final DateTime from;

  @override
  Widget build(BuildContext context) {
    final store = StoreScope.of(context);
    final occ = occurrencesBetween(store.activeEvents, from, from.add(const Duration(days: 14)));
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text('Sắp tới (14 ngày)', style: Theme.of(context).textTheme.titleMedium),
        const SizedBox(height: 8),
        if (occ.isEmpty) const Text('Chưa có việc nào. Chạm vào một ngày để thêm nhắc.'),
        for (final o in occ.take(20)) EventTile(occurrence: o, showDate: true),
      ],
    );
  }
}
