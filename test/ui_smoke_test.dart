// Bấm qua các màn hình chính để bắt lỗi bố cục và lỗi chạy.

import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lich_bloc/data/app_store.dart';
import 'package:lich_bloc/data/models.dart';
import 'package:lich_bloc/main.dart';
import 'package:lich_bloc/ui/day_page.dart';
import 'package:lich_bloc/ui/event_editor.dart';
import 'package:lich_bloc/ui/family_page.dart';

void main() {
  late Directory dir;
  late AppStore store;

  setUp(() async {
    dir = Directory.systemTemp.createTempSync('lich_bloc_ui');
    store = await AppStore.load(file: File('${dir.path}/data.json'));
  });
  tearDown(() => dir.deleteSync(recursive: true));

  Future<void> pumpApp(WidgetTester tester) async {
    tester.view.physicalSize = const Size(1080, 2340);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(LichBlocApp(store: store));
    await tester.pumpAndSettle();
  }

  testWidgets('Bốn tab mở được', (tester) async {
    await tester.runAsync(() async {
      await store.addMung1RamReminders();
      await store.addMember(
          FamilyMember(id: 'c', name: 'An', birthDate: DateTime(2026, 6, 1), color: const Color(0xFF378ADD)));
    });
    await pumpApp(tester);
    expect(find.text('Lịch Bloc'), findsOneWidget);

    await tester.tap(find.text('Lịch tháng'));
    await tester.pumpAndSettle();
    expect(find.text('T2'), findsOneWidget);

    await tester.tap(find.text('Gia đình'));
    await tester.pumpAndSettle();
    expect(find.text('An'), findsOneWidget);
    await tester.tap(find.text('An'));
    await tester.pumpAndSettle();
    expect(find.byType(MemberPage), findsOneWidget);
    expect(find.text('Lịch tiêm chủng'), findsOneWidget);
    await tester.pageBack();
    await tester.pumpAndSettle();

    await tester.tap(find.text('Hình nền'));
    await tester.pumpAndSettle();
    expect(find.text('In phần chữ Hán'), findsOneWidget);
  });

  testWidgets('Trang ngày và form thêm nhắc', (tester) async {
    await pumpApp(tester);
    final ctx = tester.element(find.byType(HomeShell));
    openDayPage(ctx, DateTime(2026, 12, 16));
    await tester.pumpAndSettle();
    expect(find.byType(DayPage), findsOneWidget);
    expect(find.text('Ghi chú'), findsOneWidget);

    await tester.tap(find.text('Thêm nhắc'));
    await tester.pumpAndSettle();
    expect(find.byType(EventEditorPage), findsOneWidget);
    // Lưu khi chưa nhập tên thì báo lỗi.
    await tester.scrollUntilVisible(
      find.widgetWithText(FilledButton, 'Lưu'),
      300,
      scrollable: find.descendant(of: find.byType(EventEditorPage), matching: find.byType(Scrollable)).first,
    );
    await tester.tap(find.text('Lưu'));
    await tester.pump();
    expect(find.descendant(of: find.byType(SnackBar), matching: find.text('Nhập tên sự kiện')), findsOneWidget);
  });
}
