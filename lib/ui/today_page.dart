// Tab "Hôm nay": tờ lịch bloc. Vuốt lên để xé sang ngày sau, vuốt xuống để
// về ngày trước, chạm để lật mặt sau (việc và ghi chú của ngày).

import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../data/models.dart';
import '../sheet/sheet_data.dart';
import '../sheet/sheet_painter.dart';
import 'app_sync.dart';
import 'day_page.dart';
import 'event_editor.dart';

class TodayPage extends StatefulWidget {
  const TodayPage({super.key});

  @override
  State<TodayPage> createState() => _TodayPageState();
}

class _TodayPageState extends State<TodayPage> with TickerProviderStateMixin {
  DateTime _day = dateOnly(DateTime.now());
  bool _showBack = false;

  // Hiệu ứng xé: tờ hiện tại bay lên và xoay nhẹ, lộ ra tờ bên dưới.
  late final AnimationController _tear = AnimationController(vsync: this, duration: const Duration(milliseconds: 420));
  late final AnimationController _flip = AnimationController(vsync: this, duration: const Duration(milliseconds: 380));
  double _drag = 0;

  @override
  void dispose() {
    _tear.dispose();
    _flip.dispose();
    super.dispose();
  }

  DateTime _offset(int days) => DateTime(_day.year, _day.month, _day.day + days);

  Future<void> _tearOff() async {
    HapticFeedback.mediumImpact();
    await _tear.forward(from: _drag.clamp(0.0, 1.0));
    setState(() {
      _day = _offset(1);
      _drag = 0;
      _showBack = false;
      _flip.value = 0;
    });
    _tear.value = 0;
  }

  void _back() {
    HapticFeedback.selectionClick();
    setState(() {
      _day = _offset(-1);
      _showBack = false;
      _flip.value = 0;
    });
  }

  void _toggleFlip() {
    setState(() => _showBack = !_showBack);
    _showBack ? _flip.forward() : _flip.reverse();
  }

  @override
  Widget build(BuildContext context) {
    final store = StoreScope.of(context);
    final style = store.sheetStyle;
    SheetData dataFor(DateTime d) => SheetData.forDate(d, reminders: store.sheetRemindersFor(d));
    final isToday = _day == dateOnly(DateTime.now());

    return Scaffold(
      backgroundColor: const Color(0xFF5E7F6B),
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        foregroundColor: Colors.white,
        title: const Text('Lịch Bloc'),
        actions: [
          if (!isToday)
            TextButton(
              onPressed: () => setState(() {
                _day = dateOnly(DateTime.now());
                _showBack = false;
                _flip.value = 0;
              }),
              child: const Text('Về hôm nay', style: TextStyle(color: Colors.white)),
            ),
          IconButton(
            tooltip: 'Thêm nhắc',
            icon: const Icon(Icons.add_alarm),
            onPressed: () => openEventEditor(context, date: _day),
          ),
        ],
      ),
      body: SafeArea(
        child: Column(
          children: [
            Expanded(
              child: Center(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
                  child: AspectRatio(
                    aspectRatio: SheetPainter.aspectRatio,
                    child: GestureDetector(
                      onTap: _toggleFlip,
                      onVerticalDragUpdate: (d) {
                        if (_showBack) return;
                        setState(() => _drag = (_drag - d.primaryDelta! / 400).clamp(0.0, 1.0));
                        _tear.value = _drag;
                      },
                      onVerticalDragEnd: (d) {
                        final v = d.primaryVelocity ?? 0;
                        if (!_showBack && (_drag > 0.25 || v < -500)) {
                          _tearOff();
                        } else if (_drag == 0 && v > 500) {
                          _back();
                        } else {
                          _tear.animateBack(0, duration: const Duration(milliseconds: 200));
                          _drag = 0;
                        }
                      },
                      child: Stack(
                        fit: StackFit.expand,
                        children: [
                          // Tờ ngày mai nằm bên dưới.
                          CustomPaint(painter: SheetPainter(data: dataFor(_offset(1)), style: style)),
                          AnimatedBuilder(
                            animation: Listenable.merge([_tear, _flip]),
                            builder: (context, _) {
                              final t = Curves.easeIn.transform(_tear.value);
                              final f = _flip.value;
                              final showingBack = f > 0.5;
                              final m = Matrix4.identity()
                                ..setEntry(3, 2, 0.0012)
                                ..translateByDouble(0, -t * 700, 0, 1)
                                ..rotateZ(-t * 0.25)
                                ..rotateY(f * math.pi);
                              return Opacity(
                                opacity: (1 - t * 0.9).clamp(0.0, 1.0),
                                child: Transform(
                                  alignment: Alignment.center,
                                  transform: m,
                                  child: showingBack
                                      ? Transform(
                                          alignment: Alignment.center,
                                          transform: Matrix4.rotationY(math.pi),
                                          child: _SheetBack(day: _day),
                                        )
                                      : CustomPaint(painter: SheetPainter(data: dataFor(_day), style: style)),
                                ),
                              );
                            },
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: Text(
                _showBack ? 'Chạm để lật lại' : 'Vuốt lên để xé · vuốt xuống về hôm trước · chạm để lật',
                style: const TextStyle(color: Colors.white70, fontSize: 12),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Mặt sau tờ lịch: giấy trơn, liệt kê việc và ghi chú của ngày.
class _SheetBack extends StatelessWidget {
  const _SheetBack({required this.day});
  final DateTime day;

  @override
  Widget build(BuildContext context) {
    final store = StoreScope.of(context);
    final occ = store.occurrencesOnDay(day);
    final note = store.noteFor(day);
    const ink = Color(0xFFC8471F);
    return Container(
      margin: const EdgeInsets.only(top: 10),
      padding: const EdgeInsets.all(18),
      decoration: const BoxDecoration(color: Color(0xFFF6F0E1)),
      child: DefaultTextStyle(
        style: const TextStyle(color: Color(0xFF5A3A2A), fontSize: 14, height: 1.4),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('${weekdayName(day)}, ${day.day}/${day.month}',
                style: const TextStyle(color: ink, fontSize: 20, fontWeight: FontWeight.w700)),
            const SizedBox(height: 12),
            const Text('VIỆC TRONG NGÀY', style: TextStyle(color: ink, fontWeight: FontWeight.w700, fontSize: 12)),
            if (occ.isEmpty) const Text('Không có việc nào.'),
            for (final o in occ.take(6))
              Text('${o.event.done ? '✓' : '•'} ${o.event.timeLabel}  ${o.event.title}',
                  maxLines: 1, overflow: TextOverflow.ellipsis),
            const SizedBox(height: 12),
            const Text('GHI CHÚ', style: TextStyle(color: ink, fontWeight: FontWeight.w700, fontSize: 12)),
            if (note.isEmpty) const Text('Chưa có ghi chú.'),
            if (note.text.trim().isNotEmpty) Text(note.text.trim(), maxLines: 4, overflow: TextOverflow.ellipsis),
            for (final i in note.items.take(5)) Text('${i.done ? '☑' : '☐'} ${i.text}', maxLines: 1, overflow: TextOverflow.ellipsis),
            const Spacer(),
            Align(
              alignment: Alignment.centerRight,
              child: FilledButton.tonalIcon(
                onPressed: () => openDayPage(context, day),
                icon: const Icon(Icons.edit_note),
                label: const Text('Mở trang ngày'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
