// Ảnh nền của người dùng: tờ lịch được ghép lên ảnh, phần còn lại giữ nguyên ảnh.

import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/painting.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lich_bloc/data/app_store.dart';
import 'package:lich_bloc/sheet/sheet_painter.dart';
import 'package:lich_bloc/sheet/sheet_renderer.dart';

const _photoColor = Color(0xFF1E40AF);

/// Ảnh PNG một màu, thay cho ảnh chụp người dùng chọn.
Future<Uint8List> _solidPng(int w, int h, Color color) async {
  final recorder = ui.PictureRecorder();
  Canvas(recorder).drawRect(Rect.fromLTWH(0, 0, w.toDouble(), h.toDouble()), Paint()..color = color);
  final image = await recorder.endRecording().toImage(w, h);
  final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
  image.dispose();
  return bytes!.buffer.asUint8List();
}

/// Màu điểm ảnh (x, y) của một PNG.
Future<Color> _pixel(Uint8List png, int x, int y) async {
  final codec = await ui.instantiateImageCodec(png);
  final image = (await codec.getNextFrame()).image;
  final rgba = (await image.toByteData(format: ui.ImageByteFormat.rawRgba))!;
  final i = (y * image.width + x) * 4;
  final c = Color.fromARGB(rgba.getUint8(i + 3), rgba.getUint8(i), rgba.getUint8(i + 1), rgba.getUint8(i + 2));
  image.dispose();
  codec.dispose();
  return c;
}

void main() {
  const size = Size(270, 585);
  final day = DateTime(2026, 12, 16);
  late Directory tmp;

  setUp(() => tmp = Directory.systemTemp.createTempSync('lich_bloc_photo_'));
  tearDown(() => tmp.deleteSync(recursive: true));

  testWidgets('Có ảnh nền: góc màn hình là ảnh, giữa là tờ lịch', (tester) async {
    await tester.runAsync(() async {
      final photo = File('${tmp.path}/nen.png')..writeAsBytesSync(await _solidPng(300, 600, _photoColor));
      final png = await renderSheetPng(day, size, style: SheetStyle(photoPath: photo.path));

      expect((await _pixel(png, 3, 3)).toARGB32(), _photoColor.toARGB32());
      expect((await _pixel(png, 3, 580)).toARGB32(), _photoColor.toARGB32());
      final sheet = WallpaperPainter.sheetRect(size, const SheetStyle());
      final mid = await _pixel(png, sheet.center.dx.round(), (sheet.top + 8).round());
      expect(mid.toARGB32(), isNot(_photoColor.toARGB32()));
    });
  });

  testWidgets('Ảnh nền bị mất thì quay về màu nền', (tester) async {
    await tester.runAsync(() async {
      final png = await renderSheetPng(day, size, style: SheetStyle(photoPath: '${tmp.path}/khong-co.png'));
      expect((await _pixel(png, 3, 3)).toARGB32(), const SheetStyle().background.toARGB32());
    });
  });

  testWidgets('Đổi ảnh thì vẽ lại ảnh tờ lịch vẽ sẵn', (tester) async {
    await tester.runAsync(() async {
      final a = File('${tmp.path}/a.png')..writeAsBytesSync(await _solidPng(10, 10, _photoColor));
      final b = File('${tmp.path}/b.png')..writeAsBytesSync(await _solidPng(10, 10, const Color(0xFF7C2D12)));
      final cache = SheetCache(Directory('${tmp.path}/sheets'));
      expect(await cache.fill(sizePx: size, days: 2, from: day, style: SheetStyle(photoPath: a.path)), 2);
      expect(await cache.fill(sizePx: size, days: 2, from: day, style: SheetStyle(photoPath: a.path)), 0);
      expect(await cache.fill(sizePx: size, days: 2, from: day, style: SheetStyle(photoPath: b.path)), 2);
      final today = File('${tmp.path}/sheets/${sheetFileName(day)}').readAsBytesSync();
      expect((await _pixel(today, 3, 3)).toARGB32(), 0xFF7C2D12);
    });
  });

  testWidgets('Lưu ảnh nền: chép vào thư mục app, JSON chỉ giữ tên file, bỏ ảnh thì xóa file', (tester) async {
    await tester.runAsync(() async {
      final dataFile = File('${tmp.path}/app/lich_bloc.json');
      final picked = File('${tmp.path}/picked.jpg')..writeAsBytesSync(await _solidPng(10, 10, _photoColor));

      final store = await AppStore.load(file: dataFile);
      await store.setSheetPhoto(picked.path);
      final first = store.sheetStyle.photoPath!;
      expect(File(first).parent.path, dataFile.parent.path);
      expect(File(first).existsSync(), isTrue);
      final saved = jsonDecode(dataFile.readAsStringSync())['sheet']['photo'] as String;
      expect(saved, isNot(contains('/')));

      // Mở lại app: đường dẫn được dựng lại từ tên file.
      final reloaded = await AppStore.load(file: dataFile);
      expect(reloaded.sheetStyle.photoPath, first);

      // Chọn ảnh khác: ảnh cũ bị xóa.
      await store.setSheetPhoto(picked.path);
      expect(File(first).existsSync(), isFalse);
      final second = store.sheetStyle.photoPath!;

      await store.clearSheetPhoto();
      expect(store.sheetStyle.photoPath, isNull);
      expect(File(second).existsSync(), isFalse);
      expect((jsonDecode(dataFile.readAsStringSync())['sheet'] as Map).containsKey('photo'), isFalse);
      expect(picked.existsSync(), isTrue);
    });
  });
}
