// "Mặt sau tờ lịch": sự kiện và ghi chú của một ngày.

import 'dart:async';

import 'package:flutter/material.dart';

import '../data/app_store.dart';
import '../data/models.dart';
import '../data/recurrence.dart';
import '../sheet/sheet_data.dart';
import 'app_sync.dart';
import 'event_editor.dart';

String weekdayName(DateTime d) =>
    const ['Thứ hai', 'Thứ ba', 'Thứ tư', 'Thứ năm', 'Thứ sáu', 'Thứ bảy', 'Chủ nhật'][d.weekday - 1];

Future<void> openDayPage(BuildContext context, DateTime day) =>
    Navigator.of(context).push(MaterialPageRoute(builder: (_) => DayPage(day: dateOnly(day))));

class DayPage extends StatelessWidget {
  const DayPage({super.key, required this.day});
  final DateTime day;

  @override
  Widget build(BuildContext context) {
    final data = SheetData.forDate(day);
    final l = data.lunar;
    return Scaffold(
      appBar: AppBar(
        title: Text('${weekdayName(day)}, ${day.day}/${day.month}/${day.year}'),
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => openEventEditor(context, date: day),
        icon: const Icon(Icons.add_alarm),
        label: const Text('Thêm nhắc'),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 96),
        children: [
          Text(
            'Âm lịch ${l.day}/${l.month}${l.isLeapMonth ? ' nhuận' : ''} · ${data.dayCanChiLine.toLowerCase()} '
            '· năm ${data.lunarYearLine.toLowerCase()}',
            style: Theme.of(context).textTheme.bodyMedium,
          ),
          if (data.holiday != null)
            Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Text(data.holiday!, style: TextStyle(color: Theme.of(context).colorScheme.primary)),
            ),
          Text('Giờ hoàng đạo: ${data.gioHoangDao.join(', ')} · Tiết ${data.tietKhi}',
              style: Theme.of(context).textTheme.bodySmall),
          const SizedBox(height: 16),
          DayEventsList(day: day),
          const SizedBox(height: 24),
          DayNoteEditor(day: day),
        ],
      ),
    );
  }
}

/// Danh sách việc trong ngày.
class DayEventsList extends StatelessWidget {
  const DayEventsList({super.key, required this.day, this.emptyText = 'Chưa có việc nào trong ngày.'});
  final DateTime day;
  final String emptyText;

  @override
  Widget build(BuildContext context) {
    final store = StoreScope.of(context);
    final occ = store.occurrencesOnDay(day);
    if (occ.isEmpty) {
      return Text(emptyText, style: Theme.of(context).textTheme.bodyMedium);
    }
    return Column(children: [for (final o in occ) EventTile(occurrence: o)]);
  }
}

class EventTile extends StatelessWidget {
  const EventTile({super.key, required this.occurrence, this.showDate = false});
  final Occurrence occurrence;
  final bool showDate;

  @override
  Widget build(BuildContext context) {
    final store = StoreScope.of(context);
    final e = occurrence.event;
    final member = store.memberById(e.memberId);
    final oneOff = e.repeat == Repeat.none;
    final d = occurrence.date;
    final subtitle = [
      if (showDate) '${d.day}/${d.month}/${d.year}',
      e.timeLabel,
      if (e.repeat != Repeat.none) e.repeat.label.toLowerCase(),
      if (member != null) member.name,
      if (e.alarm) 'báo thức',
    ].join(' · ');
    return Card(
      margin: const EdgeInsets.only(bottom: 8),
      child: ListTile(
        leading: oneOff
            ? Checkbox(value: e.done, onChanged: (v) => store.setDone(e, v ?? false))
            : CircleAvatar(
                backgroundColor: member?.color.withValues(alpha: 0.2) ?? Theme.of(context).colorScheme.primaryContainer,
                child: Icon(_iconFor(e.kind), size: 20),
              ),
        title: Text(
          e.title,
          style: e.done ? const TextStyle(decoration: TextDecoration.lineThrough) : null,
        ),
        subtitle: Text(subtitle),
        trailing: member != null
            ? Container(width: 10, height: 10, decoration: BoxDecoration(color: member.color, shape: BoxShape.circle))
            : null,
        onTap: () => openEventEditor(context, event: e),
      ),
    );
  }

  static IconData _iconFor(EventKind k) => switch (k) {
        EventKind.personal => Icons.event_note,
        EventKind.gio => Icons.local_florist_outlined,
        EventKind.family => Icons.family_restroom,
        EventKind.vaccine => Icons.vaccines_outlined,
      };
}

/// Ghi chú và danh sách việc cần làm của ngày, tự lưu khi gõ.
class DayNoteEditor extends StatefulWidget {
  const DayNoteEditor({super.key, required this.day});
  final DateTime day;

  @override
  State<DayNoteEditor> createState() => _DayNoteEditorState();
}

class _DayNoteEditorState extends State<DayNoteEditor> {
  late DayNote _note;
  late AppStore _store;
  late final TextEditingController _text;
  final _newItem = TextEditingController();
  Timer? _saveTimer;
  bool _loaded = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_loaded) return;
    _loaded = true;
    _store = StoreScope.read(context);
    final n = _store.noteFor(widget.day);
    _note = DayNote(date: n.date, text: n.text, items: [for (final i in n.items) ChecklistItem(i.text, done: i.done)]);
    _text = TextEditingController(text: _note.text);
  }

  @override
  void dispose() {
    _saveTimer?.cancel();
    _flush();
    _text.dispose();
    _newItem.dispose();
    super.dispose();
  }

  void _flush() {
    _note.text = _text.text;
    _store.saveNote(_note);
  }

  void _saveSoon() {
    _saveTimer?.cancel();
    _saveTimer = Timer(const Duration(milliseconds: 600), _flush);
  }

  void _addItem([String? text]) {
    final t = (text ?? _newItem.text).trim();
    if (t.isEmpty) return;
    setState(() => _note.items.add(ChecklistItem(t)));
    if (text == null) _newItem.clear();
    _saveSoon();
  }

  void _applyTemplate(String name) {
    for (final item in noteTemplates[name]!) {
      _addItem(item);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(child: Text('Ghi chú', style: Theme.of(context).textTheme.titleMedium)),
            PopupMenuButton<String>(
              tooltip: 'Mẫu soạn sẵn',
              icon: const Icon(Icons.playlist_add),
              onSelected: _applyTemplate,
              itemBuilder: (_) => [for (final k in noteTemplates.keys) PopupMenuItem(value: k, child: Text(k))],
            ),
          ],
        ),
        TextField(
          controller: _text,
          minLines: 3,
          maxLines: 10,
          decoration: const InputDecoration(hintText: 'Viết gì đó cho ngày này…', border: OutlineInputBorder()),
          onChanged: (_) => _saveSoon(),
        ),
        const SizedBox(height: 8),
        for (var i = 0; i < _note.items.length; i++)
          CheckboxListTile(
            contentPadding: EdgeInsets.zero,
            controlAffinity: ListTileControlAffinity.leading,
            value: _note.items[i].done,
            title: Text(
              _note.items[i].text,
              style: _note.items[i].done ? const TextStyle(decoration: TextDecoration.lineThrough) : null,
            ),
            secondary: IconButton(
              icon: const Icon(Icons.close, size: 18),
              tooltip: 'Bỏ dòng này',
              onPressed: () {
                setState(() => _note.items.removeAt(i));
                _saveSoon();
              },
            ),
            onChanged: (v) {
              setState(() => _note.items[i].done = v ?? false);
              _saveSoon();
            },
          ),
        TextField(
          controller: _newItem,
          decoration: InputDecoration(
            hintText: 'Thêm việc cần làm',
            suffixIcon: IconButton(icon: const Icon(Icons.add), onPressed: _addItem),
          ),
          onSubmitted: (_) => _addItem(),
        ),
      ],
    );
  }
}
