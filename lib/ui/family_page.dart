// Gia đình: hồ sơ các con, lịch tiêm và việc của từng bé.

import 'package:flutter/material.dart';

import '../data/app_store.dart';
import '../data/models.dart';
import '../data/recurrence.dart';
import '../lunar/lunar_calendar.dart';
import 'app_sync.dart';
import 'day_page.dart';
import 'event_editor.dart';

const childColors = [
  Color(0xFF378ADD),
  Color(0xFFD4537E),
  Color(0xFF1D9E75),
  Color(0xFFBA7517),
  Color(0xFF7F77DD),
];

String ageText(DateTime birth, DateTime now) {
  var months = (now.year - birth.year) * 12 + now.month - birth.month;
  if (now.day < birth.day) months--;
  if (months < 1) return '${now.difference(birth).inDays} ngày tuổi';
  if (months < 24) return '$months tháng tuổi';
  return '${months ~/ 12} tuổi';
}

class FamilyPage extends StatelessWidget {
  const FamilyPage({super.key});

  @override
  Widget build(BuildContext context) {
    final store = StoreScope.of(context);
    final now = DateTime.now();
    return Scaffold(
      appBar: AppBar(title: const Text('Gia đình')),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => showChildDialog(context),
        icon: const Icon(Icons.person_add_alt),
        label: const Text('Thêm con'),
      ),
      body: store.children.isEmpty
          ? const Padding(
              padding: EdgeInsets.all(24),
              child: Text(
                'Thêm hồ sơ cho từng bé: app tự tạo lịch tiêm chủng từ ngày sinh và nhắc trước 1 ngày. '
                'Việc của mỗi bé có màu riêng trên lịch.',
              ),
            )
          : ListView(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 96),
              children: [
                for (final c in store.children)
                  Card(
                    child: ListTile(
                      leading: CircleAvatar(
                        backgroundColor: c.color,
                        child: Text(c.name.characters.first.toUpperCase(), style: const TextStyle(color: Colors.white)),
                      ),
                      title: Text(c.name),
                      subtitle: Text('${ageText(c.birthDate, now)} · ${_nextVaccineText(store, c, now)}'),
                      trailing: const Icon(Icons.chevron_right),
                      onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => ChildPage(childId: c.id))),
                    ),
                  ),
              ],
            ),
    );
  }

  static String _nextVaccineText(AppStore store, Child c, DateTime now) {
    final pending = store.events
        .where((e) => e.childId == c.id && e.kind == EventKind.vaccine && !e.done)
        .toList()
      ..sort((a, b) => a.startDate.compareTo(b.startDate));
    if (pending.isEmpty) return 'không còn mũi tiêm chờ';
    final d = pending.first.startDate;
    return 'mũi tới ${d.day}/${d.month}/${d.year}';
  }
}

Future<void> showChildDialog(BuildContext context, {Child? child}) async {
  final store = StoreScope.read(context);
  final name = TextEditingController(text: child?.name ?? '');
  var birth = child?.birthDate;
  var color = child?.color ?? childColors[store.children.length % childColors.length];
  var withVaccines = true;
  String? error;
  await showDialog<void>(
    context: context,
    builder: (context) => StatefulBuilder(
      builder: (context, setState) => AlertDialog(
        title: Text(child == null ? 'Thêm con' : 'Sửa hồ sơ'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              TextField(
                controller: name,
                autofocus: child == null,
                decoration: const InputDecoration(labelText: 'Tên gọi', hintText: 'Bé An'),
              ),
              const SizedBox(height: 12),
              OutlinedButton.icon(
                icon: const Icon(Icons.cake_outlined),
                label: Text(birth == null
                    ? 'Chọn ngày sinh'
                    : 'Sinh ${birth!.day}/${birth!.month}/${birth!.year} '
                        '(âm ${solarToLunar(birth!).day}/${solarToLunar(birth!).month})'),
                onPressed: () async {
                  final d = await showDatePicker(
                    context: context,
                    initialDate: birth ?? DateTime.now(),
                    firstDate: DateTime(2000),
                    lastDate: DateTime.now().add(const Duration(days: 300)),
                  );
                  if (d != null) setState(() => birth = d);
                },
              ),
              const SizedBox(height: 12),
              Wrap(
                spacing: 8,
                children: [
                  for (final c in childColors)
                    GestureDetector(
                      onTap: () => setState(() => color = c),
                      child: CircleAvatar(
                        radius: 14,
                        backgroundColor: c,
                        child: c == color ? const Icon(Icons.check, size: 16, color: Colors.white) : null,
                      ),
                    ),
                ],
              ),
              if (child == null)
                CheckboxListTile(
                  contentPadding: EdgeInsets.zero,
                  value: withVaccines,
                  onChanged: (v) => setState(() => withVaccines = v ?? true),
                  title: const Text('Tạo lịch tiêm chủng mở rộng'),
                  subtitle: const Text('Lịch tham khảo, sửa được từng mũi'),
                ),
              if (error != null) Text(error!, style: TextStyle(color: Theme.of(context).colorScheme.error, fontSize: 13)),
            ],
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: const Text('Hủy')),
          FilledButton(
            onPressed: () async {
              if (name.text.trim().isEmpty || birth == null) {
                setState(() => error = 'Nhập tên và chọn ngày sinh');
                return;
              }
              if (child == null) {
                await store.addChild(
                  Child(id: AppStore.newId(), name: name.text.trim(), birthDate: birth!, color: color),
                  withVaccines: withVaccines,
                );
              } else {
                child
                  ..name = name.text.trim()
                  ..birthDate = birth!
                  ..color = color;
                await store.updateChild(child);
              }
              if (context.mounted) Navigator.pop(context);
            },
            child: const Text('Lưu'),
          ),
        ],
      ),
    ),
  );
}

class ChildPage extends StatelessWidget {
  const ChildPage({super.key, required this.childId});
  final String childId;

  @override
  Widget build(BuildContext context) {
    final store = StoreScope.of(context);
    final child = store.childById(childId);
    if (child == null) return const Scaffold(body: SizedBox.shrink());
    final now = DateTime.now();
    final vaccines = store.events.where((e) => e.childId == childId && e.kind == EventKind.vaccine).toList()
      ..sort((a, b) => a.startDate.compareTo(b.startDate));
    final others = store.events.where((e) => e.childId == childId && e.kind != EventKind.vaccine).toList()
      ..sort((a, b) => a.startDate.compareTo(b.startDate));
    final doneCount = vaccines.where((e) => e.done).length;

    return Scaffold(
      appBar: AppBar(
        title: Text(child.name),
        actions: [
          IconButton(icon: const Icon(Icons.edit_outlined), tooltip: 'Sửa hồ sơ', onPressed: () => showChildDialog(context, child: child)),
          IconButton(
            icon: const Icon(Icons.delete_outline),
            tooltip: 'Xóa hồ sơ',
            onPressed: () async {
              final ok = await showDialog<bool>(
                context: context,
                builder: (context) => AlertDialog(
                  title: Text('Xóa hồ sơ ${child.name}?'),
                  content: const Text('Lịch tiêm và mọi việc của bé cũng bị xóa.'),
                  actions: [
                    TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Hủy')),
                    TextButton(onPressed: () => Navigator.pop(context, true), child: const Text('Xóa')),
                  ],
                ),
              );
              if (ok == true && context.mounted) {
                Navigator.pop(context);
                await store.deleteChild(childId);
              }
            },
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => openEventEditor(context, childId: childId, kind: EventKind.child),
        icon: const Icon(Icons.add),
        label: const Text('Thêm việc của bé'),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 96),
        children: [
          Text(
            'Sinh ${child.birthDate.day}/${child.birthDate.month}/${child.birthDate.year} · ${ageText(child.birthDate, now)}',
            style: Theme.of(context).textTheme.bodyMedium,
          ),
          const SizedBox(height: 16),
          if (others.isNotEmpty) ...[
            Text('Việc của bé', style: Theme.of(context).textTheme.titleMedium),
            const SizedBox(height: 8),
            for (final e in others) EventTile(occurrence: Occurrence(e, e.startDate), showDate: true),
            const SizedBox(height: 16),
          ],
          Row(
            children: [
              Expanded(child: Text('Lịch tiêm chủng', style: Theme.of(context).textTheme.titleMedium)),
              Text('$doneCount/${vaccines.length} mũi'),
              IconButton(
                icon: const Icon(Icons.add),
                tooltip: 'Thêm mũi dịch vụ',
                onPressed: () => openEventEditor(context, childId: childId, kind: EventKind.vaccine),
              ),
            ],
          ),
          Text(
            'Lịch tham khảo theo chương trình Tiêm chủng mở rộng; hỏi lại trạm y tế để có ngày chính xác. '
            'Đánh dấu mũi đã tiêm để không bị nhắc.',
            style: Theme.of(context).textTheme.bodySmall,
          ),
          const SizedBox(height: 8),
          for (final e in vaccines)
            Card(
              margin: const EdgeInsets.only(bottom: 6),
              child: CheckboxListTile(
                value: e.done,
                onChanged: (v) => store.setDone(e, v ?? false),
                controlAffinity: ListTileControlAffinity.leading,
                title: Text(e.title.replaceFirst('${child.name}: ', ''),
                    style: e.done ? const TextStyle(decoration: TextDecoration.lineThrough) : null),
                subtitle: Text(_dueText(e.startDate, e.done, now)),
                secondary: IconButton(
                  icon: const Icon(Icons.edit_calendar_outlined),
                  tooltip: 'Đổi ngày tiêm',
                  onPressed: () => openEventEditor(context, event: e),
                ),
              ),
            ),
          const SizedBox(height: 8),
          TextButton.icon(
            onPressed: () => openDayPage(context, now),
            icon: const Icon(Icons.today),
            label: const Text('Xem việc hôm nay'),
          ),
        ],
      ),
    );
  }

  static String _dueText(DateTime due, bool done, DateTime now) {
    final d = '${due.day}/${due.month}/${due.year}';
    if (done) return 'Đã tiêm · dự kiến $d';
    final days = dateOnly(due).difference(dateOnly(now)).inDays;
    if (days < 0) return 'Quá hạn ${-days} ngày · $d';
    if (days == 0) return 'Hôm nay';
    return 'Còn $days ngày · $d';
  }
}
