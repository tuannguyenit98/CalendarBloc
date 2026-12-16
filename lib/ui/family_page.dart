// Gia đình: ông bà, bố mẹ, các con và người thân; việc của từng người, lịch tiêm của các con.

import 'package:flutter/material.dart';

import '../data/app_store.dart';
import '../data/models.dart';
import '../data/recurrence.dart';
import '../lunar/lunar_calendar.dart';
import 'app_sync.dart';
import 'day_page.dart';
import 'event_editor.dart';

const memberColors = [
  Color(0xFF378ADD),
  Color(0xFFD4537E),
  Color(0xFF1D9E75),
  Color(0xFFBA7517),
  Color(0xFF7F77DD),
  Color(0xFFC0392B),
  Color(0xFF5D6D7E),
  Color(0xFF8E6C3A),
];

String ageText(DateTime birth, DateTime now) {
  var months = (now.year - birth.year) * 12 + now.month - birth.month;
  if (now.day < birth.day) months--;
  if (months < 1) return '${now.difference(birth).inDays} ngày tuổi';
  if (months < 24) return '$months tháng tuổi';
  return '${months ~/ 12} tuổi';
}

/// "Sinh 12/3/1950 (âm 24/1)".
String birthText(DateTime birth) {
  final l = solarToLunar(birth);
  return 'Sinh ${birth.day}/${birth.month}/${birth.year} (âm ${l.day}/${l.month}${l.isLeapMonth ? ' nhuận' : ''})';
}

class FamilyPage extends StatelessWidget {
  const FamilyPage({super.key});

  @override
  Widget build(BuildContext context) {
    final store = StoreScope.of(context);
    final now = DateTime.now();
    final groups = <String, List<FamilyMember>>{};
    for (final m in store.sortedMembers) {
      groups.putIfAbsent(m.role.group, () => []).add(m);
    }
    return Scaffold(
      appBar: AppBar(title: const Text('Gia đình')),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => showMemberDialog(context),
        icon: const Icon(Icons.person_add_alt),
        label: const Text('Thêm người'),
      ),
      body: store.members.isEmpty
          ? const Padding(
              padding: EdgeInsets.all(24),
              child: Text(
                'Thêm ông bà, bố mẹ, các con và người thân. Việc của mỗi người có màu riêng trên lịch. '
                'Với các con, app tự tạo lịch tiêm chủng từ ngày sinh và nhắc trước 1 ngày.',
              ),
            )
          : ListView(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 96),
              children: [
                for (final g in groups.entries) ...[
                  Padding(
                    padding: const EdgeInsets.fromLTRB(4, 12, 4, 4),
                    child: Text(g.key, style: Theme.of(context).textTheme.titleSmall),
                  ),
                  for (final m in g.value)
                    Card(
                      child: ListTile(
                        leading: CircleAvatar(
                          backgroundColor: m.color,
                          child: Text(m.name.characters.first.toUpperCase(), style: const TextStyle(color: Colors.white)),
                        ),
                        title: Text(m.name),
                        subtitle: _subtitle(store, m, now).isEmpty ? null : Text(_subtitle(store, m, now)),
                        trailing: const Icon(Icons.chevron_right),
                        onTap: () =>
                            Navigator.of(context).push(MaterialPageRoute(builder: (_) => MemberPage(memberId: m.id))),
                      ),
                    ),
                ],
              ],
            ),
    );
  }

  static String _subtitle(AppStore store, FamilyMember m, DateTime now) {
    final birth = m.birthDate;
    return [
      // Tên đã là vai trò (ví dụ "Bà nội") thì không lặp lại.
      if (m.name != m.role.label) m.role.label,
      if (birth != null) ageText(birth, now),
      if (m.role.isChild) _nextVaccineText(store, m),
    ].join(' · ');
  }

  static String _nextVaccineText(AppStore store, FamilyMember m) {
    final pending = store.events.where((e) => e.memberId == m.id && e.kind == EventKind.vaccine && !e.done).toList()
      ..sort((a, b) => a.startDate.compareTo(b.startDate));
    if (pending.isEmpty) return 'không còn mũi tiêm chờ';
    final d = pending.first.startDate;
    return 'mũi tới ${d.day}/${d.month}/${d.year}';
  }
}

String _nameHint(FamilyRole role) => switch (role) {
      FamilyRole.con => 'Bé An',
      FamilyRole.khac => 'Cô Lan, chú Minh...',
      _ => role.label,
    };

Future<void> showMemberDialog(BuildContext context, {FamilyMember? member}) async {
  final store = StoreScope.read(context);
  final name = TextEditingController(text: member?.name ?? '');
  var role = member?.role ?? FamilyRole.con;
  var birth = member?.birthDate;
  var color = member?.color ?? memberColors[store.members.length % memberColors.length];
  var withVaccines = true;
  String? error;
  await showDialog<void>(
    context: context,
    builder: (context) => StatefulBuilder(
      builder: (context, setState) => AlertDialog(
        title: Text(member == null ? 'Thêm người' : 'Sửa thông tin'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Wrap(
                spacing: 6,
                runSpacing: 0,
                children: [
                  for (final r in FamilyRole.values)
                    ChoiceChip(
                      label: Text(r.label),
                      selected: r == role,
                      onSelected: (_) => setState(() {
                        role = r;
                        error = null;
                      }),
                    ),
                ],
              ),
              const SizedBox(height: 8),
              TextField(
                controller: name,
                decoration: InputDecoration(
                  labelText: role.isChild || role == FamilyRole.khac ? 'Tên gọi' : 'Tên gọi (không bắt buộc)',
                  hintText: _nameHint(role),
                ),
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      icon: const Icon(Icons.cake_outlined),
                      label: Text(birth == null
                          ? (role.isChild ? 'Chọn ngày sinh' : 'Ngày sinh (không bắt buộc)')
                          : birthText(birth!)),
                      onPressed: () async {
                        final d = await showDatePicker(
                          context: context,
                          initialDate: birth ?? (role.isChild ? DateTime.now() : DateTime(1960)),
                          firstDate: DateTime(1900),
                          lastDate: DateTime.now().add(const Duration(days: 300)),
                        );
                        if (d != null) setState(() => birth = d);
                      },
                    ),
                  ),
                  if (birth != null && !role.isChild)
                    IconButton(
                      tooltip: 'Bỏ ngày sinh',
                      icon: const Icon(Icons.close),
                      onPressed: () => setState(() => birth = null),
                    ),
                ],
              ),
              const SizedBox(height: 12),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final c in memberColors)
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
              if (member == null && role.isChild)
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
              // Ông bà, bố mẹ không nhập tên thì gọi theo vai trò.
              final typed = name.text.trim();
              final finalName = typed.isNotEmpty || role.isChild || role == FamilyRole.khac ? typed : role.label;
              if (finalName.isEmpty) {
                setState(() => error = 'Nhập tên gọi');
                return;
              }
              if (role.isChild && birth == null) {
                setState(() => error = 'Chọn ngày sinh của bé');
                return;
              }
              if (member == null) {
                await store.addMember(
                  FamilyMember(id: AppStore.newId(), name: finalName, role: role, birthDate: birth, color: color),
                  withVaccines: withVaccines,
                );
              } else {
                member
                  ..name = finalName
                  ..role = role
                  ..birthDate = birth
                  ..color = color;
                await store.updateMember(member);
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

class MemberPage extends StatelessWidget {
  const MemberPage({super.key, required this.memberId});
  final String memberId;

  @override
  Widget build(BuildContext context) {
    final store = StoreScope.of(context);
    final member = store.memberById(memberId);
    if (member == null) return const Scaffold(body: SizedBox.shrink());
    final now = DateTime.now();
    final birth = member.birthDate;
    final vaccines = store.events.where((e) => e.memberId == memberId && e.kind == EventKind.vaccine).toList()
      ..sort((a, b) => a.startDate.compareTo(b.startDate));
    final others = store.events.where((e) => e.memberId == memberId && e.kind != EventKind.vaccine).toList()
      ..sort((a, b) => a.startDate.compareTo(b.startDate));
    final doneCount = vaccines.where((e) => e.done).length;
    final showVaccines = member.role.isChild || vaccines.isNotEmpty;

    return Scaffold(
      appBar: AppBar(
        title: Text(member.name),
        actions: [
          IconButton(
              icon: const Icon(Icons.edit_outlined),
              tooltip: 'Sửa thông tin',
              onPressed: () => showMemberDialog(context, member: member)),
          IconButton(
            icon: const Icon(Icons.delete_outline),
            tooltip: 'Xóa',
            onPressed: () async {
              final ok = await showDialog<bool>(
                context: context,
                builder: (context) => AlertDialog(
                  title: Text('Xóa ${member.name}?'),
                  content: Text(showVaccines
                      ? 'Lịch tiêm và mọi việc của ${member.name} cũng bị xóa.'
                      : 'Mọi việc của ${member.name} cũng bị xóa.'),
                  actions: [
                    TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Hủy')),
                    TextButton(onPressed: () => Navigator.pop(context, true), child: const Text('Xóa')),
                  ],
                ),
              );
              if (ok == true && context.mounted) {
                Navigator.pop(context);
                await store.deleteMember(memberId);
              }
            },
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => openEventEditor(context, memberId: memberId, kind: EventKind.family),
        icon: const Icon(Icons.add),
        label: Text('Thêm việc của ${member.name}'),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 96),
        children: [
          if (member.name != member.role.label || birth != null) ...[
            Text(
              [
                if (member.name != member.role.label) member.role.label,
                if (birth != null) '${birthText(birth)} · ${ageText(birth, now)}',
              ].join(' · '),
              style: Theme.of(context).textTheme.bodyMedium,
            ),
            const SizedBox(height: 16),
          ],
          Text('Việc của ${member.name}', style: Theme.of(context).textTheme.titleMedium),
          const SizedBox(height: 8),
          if (others.isEmpty)
            Text(
              'Chưa có việc nào. Thêm lịch khám, sinh nhật, ngày mừng thọ, việc đưa đón...',
              style: Theme.of(context).textTheme.bodySmall,
            )
          else
            for (final e in others) EventTile(occurrence: Occurrence(e, e.startDate), showDate: true),
          const SizedBox(height: 16),
          if (showVaccines) ...[
            Row(
              children: [
                Expanded(child: Text('Lịch tiêm chủng', style: Theme.of(context).textTheme.titleMedium)),
                Text('$doneCount/${vaccines.length} mũi'),
                IconButton(
                  icon: const Icon(Icons.add),
                  tooltip: 'Thêm mũi dịch vụ',
                  onPressed: () => openEventEditor(context, memberId: memberId, kind: EventKind.vaccine),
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
                  title: Text(e.title.replaceFirst('${member.name}: ', ''),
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
          ],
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
