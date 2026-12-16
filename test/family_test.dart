// Gia đình nhiều thế hệ: ông bà, bố mẹ, con; đọc được dữ liệu bản cũ (chỉ có con).

import 'dart:convert';
import 'dart:io';
import 'dart:ui' show Color;

import 'package:flutter_test/flutter_test.dart';
import 'package:lich_bloc/data/app_store.dart';
import 'package:lich_bloc/data/models.dart';
import 'package:lich_bloc/data/vaccine_schedule.dart';

void main() {
  late Directory dir;
  late File file;

  setUp(() {
    dir = Directory.systemTemp.createTempSync('lich_bloc_family_');
    file = File('${dir.path}/lich_bloc.json');
  });
  tearDown(() => dir.deleteSync(recursive: true));

  test('Đọc dữ liệu bản cũ: hồ sơ con và việc của con', () async {
    file.writeAsStringSync(jsonEncode({
      'version': 1,
      'children': [
        {'id': 'c1', 'name': 'Bé An', 'birthDate': '2026-01-01', 'color': 0xFF378ADD},
      ],
      'events': [
        {'id': 'e1', 'title': 'Đón bé', 'kind': 'child', 'childId': 'c1', 'startDate': '2026-12-16', 'repeat': 'none'},
      ],
    }));
    final store = await AppStore.load(file: file);
    final an = store.members.single;
    expect(an.role, FamilyRole.con);
    expect(an.birthDate, DateTime(2026, 1, 1));
    final e = store.events.single;
    expect(e.kind, EventKind.family);
    expect(e.memberId, 'c1');

    // Lưu lại theo khóa mới.
    await store.setRemindersOnSheet(true);
    final j = jsonDecode(file.readAsStringSync()) as Map<String, dynamic>;
    expect(j.containsKey('children'), isFalse);
    expect((j['members'] as List).single['role'], 'con');
    expect((j['events'] as List).single['memberId'], 'c1');
    expect((j['events'] as List).single['kind'], 'family');
  });

  test('Ông bà, bố mẹ không cần ngày sinh và không có lịch tiêm', () async {
    final store = await AppStore.load(file: file);
    await store.addMember(FamilyMember(id: 'b', name: 'Bà nội', role: FamilyRole.baNoi, color: const Color(0xFF000000)));
    await store.addMember(FamilyMember(id: 'm', name: 'Mẹ', role: FamilyRole.me, color: const Color(0xFF000000)));
    expect(store.events, isEmpty);

    final again = await AppStore.load(file: file);
    final ba = again.memberById('b')!;
    expect(ba.role, FamilyRole.baNoi);
    expect(ba.birthDate, isNull);
  });

  test('Chỉ con có ngày sinh mới tạo lịch tiêm', () async {
    final store = await AppStore.load(file: file);
    await store.addMember(FamilyMember(
        id: 'o', name: 'Ông ngoại', role: FamilyRole.ongNgoai, birthDate: DateTime(1950, 3, 2), color: const Color(0xFF000000)));
    expect(store.events, isEmpty);
    await store.addMember(
        FamilyMember(id: 'c', name: 'Bé Na', role: FamilyRole.con, birthDate: DateTime(2026, 6, 1), color: const Color(0xFF000000)));
    expect(store.events.where((e) => e.kind == EventKind.vaccine && e.memberId == 'c').length, tcmrSchedule.length);
    expect(store.childMembers.map((m) => m.id), ['c']);
  });

  test('Xóa một người thì xóa việc của người đó, giữ việc người khác', () async {
    final store = await AppStore.load(file: file);
    await store.addMember(FamilyMember(id: 'b', name: 'Bố', role: FamilyRole.bo, color: const Color(0xFF000000)));
    await store.addMember(FamilyMember(id: 'm', name: 'Mẹ', role: FamilyRole.me, color: const Color(0xFF000000)));
    for (final (id, who) in [('e1', 'b'), ('e2', 'm')]) {
      await store.upsertEvent(
          EventItem(id: id, title: 'Khám', kind: EventKind.family, memberId: who, startDate: DateTime(2026, 12, 20)));
    }
    await store.deleteMember('b');
    expect(store.events.map((e) => e.id), ['e2']);
  });

  test('Thứ tự: ông bà, bố mẹ, con lớn trước con nhỏ, người thân khác', () async {
    final store = await AppStore.load(file: file);
    const c = Color(0xFF000000);
    for (final m in [
      FamilyMember(id: 'k', name: 'Cô Lan', role: FamilyRole.khac, color: c),
      FamilyMember(id: 'c2', name: 'Bé Na', role: FamilyRole.con, birthDate: DateTime(2024, 1, 1), color: c),
      FamilyMember(id: 'me', name: 'Mẹ', role: FamilyRole.me, color: c),
      FamilyMember(id: 'c1', name: 'Bé An', role: FamilyRole.con, birthDate: DateTime(2020, 1, 1), color: c),
      FamilyMember(id: 'bn', name: 'Bà ngoại', role: FamilyRole.baNgoai, color: c),
      FamilyMember(id: 'bo', name: 'Bố', role: FamilyRole.bo, color: c),
    ]) {
      await store.addMember(m, withVaccines: false);
    }
    expect(store.sortedMembers.map((m) => m.id), ['bn', 'bo', 'me', 'c1', 'c2', 'k']);
  });
}
