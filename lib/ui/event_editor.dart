// Thêm / sửa một sự kiện nhắc nhở.

import 'package:flutter/material.dart';

import '../data/app_store.dart';
import '../data/models.dart';
import '../lunar/lunar_calendar.dart';
import '../notifications/reminder_scheduler.dart';
import 'app_sync.dart';

Future<void> openEventEditor(
  BuildContext context, {
  EventItem? event,
  DateTime? date,
  String? memberId,
  EventKind? kind,
}) {
  return Navigator.of(context).push(MaterialPageRoute(
    builder: (_) => EventEditorPage(event: event, initialDate: date, memberId: memberId, kind: kind),
  ));
}

class EventEditorPage extends StatefulWidget {
  const EventEditorPage({super.key, this.event, this.initialDate, this.memberId, this.kind});

  final EventItem? event;
  final DateTime? initialDate;
  final String? memberId;
  final EventKind? kind;

  @override
  State<EventEditorPage> createState() => _EventEditorPageState();
}

class _EventEditorPageState extends State<EventEditorPage> {
  late final TextEditingController _title;
  late final TextEditingController _note;
  late EventKind _kind;
  String? _memberId;
  late DateTime _date;
  int? _minutes;
  late Repeat _repeat;
  late Set<int> _remind;
  late ReminderSound _sound;
  late bool _alarm;
  String? _error;

  bool get _isNew => widget.event == null;

  /// Người có thể gán cho việc này: cả nhà với việc người nhà, chỉ các con với tiêm chủng.
  List<FamilyMember> _memberChoices(AppStore store) => switch (_kind) {
        EventKind.family => store.sortedMembers,
        EventKind.vaccine => store.sortedMembers.where((m) => m.role.isChild).toList(),
        _ => const [],
      };

  @override
  void initState() {
    super.initState();
    final e = widget.event;
    _title = TextEditingController(text: e?.title ?? '');
    _note = TextEditingController(text: e?.note ?? '');
    _kind = e?.kind ?? widget.kind ?? (widget.memberId != null ? EventKind.family : EventKind.personal);
    _memberId = e?.memberId ?? widget.memberId;
    _date = dateOnly(e?.startDate ?? widget.initialDate ?? DateTime.now());
    _minutes = e != null ? e.minutes : 8 * 60;
    _repeat = e?.repeat ?? (_kind == EventKind.gio ? Repeat.yearlyLunar : Repeat.none);
    _remind = {...(e?.remindBefore ?? (_kind == EventKind.gio ? [4320, 1440] : [0]))};
    _sound = e?.sound ?? (_kind == EventKind.gio ? ReminderSound.chuongChua : ReminderSound.chuongGio);
    _alarm = e?.alarm ?? false;
  }

  @override
  void dispose() {
    _title.dispose();
    _note.dispose();
    super.dispose();
  }

  String _lunarText(DateTime d) {
    final l = solarToLunar(d);
    return 'Âm lịch: ${l.day}/${l.month}${l.isLeapMonth ? ' nhuận' : ''}/${l.year}';
  }

  Future<void> _pickDate() async {
    final d = await showDatePicker(
      context: context,
      initialDate: _date,
      firstDate: DateTime(1950),
      lastDate: DateTime(2100),
      helpText: 'Chọn ngày (dương lịch)',
    );
    if (d != null) setState(() => _date = d);
  }

  Future<void> _pickTime() async {
    final m = _minutes ?? 8 * 60;
    final t = await showTimePicker(
      context: context,
      initialTime: TimeOfDay(hour: m ~/ 60, minute: m % 60),
      builder: (context, child) =>
          MediaQuery(data: MediaQuery.of(context).copyWith(alwaysUse24HourFormat: true), child: child!),
    );
    if (t != null) setState(() => _minutes = t.hour * 60 + t.minute);
  }

  /// Báo lỗi ở ô tên và cả ở thanh thông báo dưới đáy (nút Lưu nằm cuối form).
  void _fail(String message) {
    setState(() => _error = message);
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _save() async {
    final title = _title.text.trim();
    if (title.isEmpty) {
      _fail('Nhập tên sự kiện');
      return;
    }
    if (_remind.isEmpty) {
      _fail('Chọn ít nhất một mốc nhắc');
      return;
    }
    final store = StoreScope.read(context);
    final l = solarToLunar(_date);
    final e = widget.event ?? EventItem(id: AppStore.newId(), title: title, kind: _kind, startDate: _date);
    e
      ..title = title
      ..kind = _kind
      ..memberId = (_kind == EventKind.family || _kind == EventKind.vaccine) ? _memberId : null
      ..startDate = _date
      ..lunarDay = l.day
      ..lunarMonth = l.month
      ..lunarLeap = l.isLeapMonth
      ..minutes = _minutes
      ..repeat = _repeat
      ..remindBefore = (_remind.toList()..sort())
      ..sound = _sound
      ..alarm = _alarm
      ..note = _note.text.trim().isEmpty ? null : _note.text.trim();
    await store.upsertEvent(e);
    await ReminderScheduler.instance.requestPermissions();
    if (mounted) Navigator.of(context).pop();
  }

  Future<void> _delete() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Xóa sự kiện?'),
        content: Text('"${widget.event!.title}" và mọi lần nhắc của nó sẽ bị xóa.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Hủy')),
          TextButton(onPressed: () => Navigator.pop(context, true), child: const Text('Xóa')),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    await StoreScope.read(context).deleteEvent(widget.event!.id);
    if (mounted) Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final store = StoreScope.of(context);
    final l = solarToLunar(_date);
    return Scaffold(
      appBar: AppBar(
        title: Text(_isNew ? 'Thêm sự kiện' : 'Sửa sự kiện'),
        actions: [
          if (!_isNew) IconButton(onPressed: _delete, icon: const Icon(Icons.delete_outline), tooltip: 'Xóa'),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
        children: [
          TextField(
            controller: _title,
            autofocus: _isNew,
            decoration: InputDecoration(labelText: 'Tên sự kiện', hintText: 'Giỗ ông nội', errorText: _error),
            onChanged: (_) => setState(() => _error = null),
          ),
          const SizedBox(height: 16),
          DropdownButtonFormField<EventKind>(
            isExpanded: true,
            initialValue: _kind,
            decoration: const InputDecoration(labelText: 'Loại'),
            items: [for (final k in EventKind.values) DropdownMenuItem(value: k, child: Text(k.label))],
            onChanged: (k) => setState(() {
              _kind = k!;
              // Tiêm chủng chỉ dành cho các con.
              if (_kind == EventKind.vaccine && store.memberById(_memberId)?.role.isChild != true) _memberId = null;
            }),
          ),
          if (_memberChoices(store).isNotEmpty) ...[
            const SizedBox(height: 16),
            DropdownButtonFormField<String?>(
              key: ValueKey(_kind),
              isExpanded: true,
              initialValue: _memberChoices(store).any((m) => m.id == _memberId) ? _memberId : null,
              decoration: InputDecoration(labelText: _kind == EventKind.vaccine ? 'Của bé' : 'Của ai'),
              items: [
                const DropdownMenuItem<String?>(value: null, child: Text('Cả nhà')),
                for (final m in _memberChoices(store)) DropdownMenuItem<String?>(value: m.id, child: Text(m.name)),
              ],
              onChanged: (v) => setState(() => _memberId = v),
            ),
          ],
          const SizedBox(height: 8),
          ListTile(
            contentPadding: EdgeInsets.zero,
            leading: const Icon(Icons.event),
            title: Text('Ngày ${_date.day}/${_date.month}/${_date.year}'),
            subtitle: Text(_lunarText(_date)),
            onTap: _pickDate,
          ),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text('Cả ngày'),
            subtitle: const Text('Nhắc lúc 7:00 sáng'),
            value: _minutes == null,
            onChanged: (v) => setState(() => _minutes = v ? null : 8 * 60),
          ),
          if (_minutes != null)
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const Icon(Icons.schedule),
              title: Text('Lúc ${(_minutes! ~/ 60).toString().padLeft(2, '0')}:${(_minutes! % 60).toString().padLeft(2, '0')}'),
              onTap: _pickTime,
            ),
          DropdownButtonFormField<Repeat>(
            isExpanded: true,
            initialValue: _repeat,
            decoration: const InputDecoration(labelText: 'Lặp lại'),
            items: [for (final r in Repeat.values) DropdownMenuItem(value: r, child: Text(r.label))],
            onChanged: (r) => setState(() => _repeat = r!),
          ),
          if (_repeat.isLunar)
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Text(
                _repeat == Repeat.yearlyLunar
                    ? 'Nhắc mỗi năm vào ngày ${l.day} tháng ${l.month}${l.isLeapMonth ? ' nhuận' : ''} âm lịch. '
                        'Tháng thiếu không có ngày 30 thì nhắc ngày 29.'
                    : 'Nhắc mỗi tháng vào ngày ${l.day} âm lịch, kể cả tháng nhuận.',
                style: Theme.of(context).textTheme.bodySmall,
              ),
            ),
          const SizedBox(height: 20),
          Text('Nhắc trước', style: Theme.of(context).textTheme.titleSmall),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 4,
            children: [
              for (final entry in remindOptions.entries)
                FilterChip(
                  label: Text(entry.value),
                  selected: _remind.contains(entry.key),
                  onSelected: (on) => setState(() {
                    on ? _remind.add(entry.key) : _remind.remove(entry.key);
                    _error = null;
                  }),
                ),
            ],
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              Expanded(
                child: DropdownButtonFormField<ReminderSound>(
                  isExpanded: true,
                  initialValue: _sound,
                  decoration: const InputDecoration(labelText: 'Âm báo'),
                  items: [for (final s in ReminderSound.values) DropdownMenuItem(value: s, child: Text(s.label))],
                  onChanged: (s) => setState(() => _sound = s!),
                ),
              ),
              const SizedBox(width: 8),
              OutlinedButton.icon(
                onPressed: () async {
                  await ReminderScheduler.instance.requestPermissions();
                  await ReminderScheduler.instance.preview(_sound, alarm: _alarm);
                },
                icon: const Icon(Icons.volume_up_outlined),
                label: const Text('Nghe thử'),
              ),
            ],
          ),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text('Báo thức'),
            subtitle: const Text('Kêu liên tục, hiện toàn màn hình tới khi tắt (lúc đúng giờ)'),
            value: _alarm,
            onChanged: (v) => setState(() => _alarm = v),
          ),
          TextField(
            controller: _note,
            minLines: 2,
            maxLines: 5,
            decoration: const InputDecoration(labelText: 'Ghi chú', border: OutlineInputBorder()),
          ),
          const SizedBox(height: 24),
          FilledButton(onPressed: _save, child: const Text('Lưu')),
        ],
      ),
    );
  }
}
