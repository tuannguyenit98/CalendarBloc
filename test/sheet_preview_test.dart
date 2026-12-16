// Vẽ thử tờ lịch ra build/preview/*.png để xem bằng mắt.
//
// Trong flutter test, chữ mặc định là các ô vuông (font Ahem), nên test này
// nạp font có sẵn của Windows để thay tạm: Impact ~ Anton, Arial thay Oswald,
// SimSun cho chữ Hán. Trên máy khác (macOS/Linux) test vẫn chạy, chỉ là chữ ra ô vuông.

import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lich_bloc/sheet/sheet_painter.dart';
import 'package:lich_bloc/sheet/sheet_renderer.dart';

Future<void> _loadFont(String family, List<String> paths) async {
  final loader = FontLoader(family);
  var any = false;
  for (final p in paths) {
    final f = File(p);
    if (f.existsSync()) {
      loader.addFont(Future.value(ByteData.sublistView(f.readAsBytesSync())));
      any = true;
    }
  }
  if (any) await loader.load();
}

void main() {
  testWidgets('Vẽ thử tờ lịch', (tester) async {
    await tester.runAsync(() async {
      const fonts = r'C:\Windows\Fonts';
      const mac = '/System/Library/Fonts/Supplemental';
      await _loadFont(SheetFonts.number, ['$fonts\\impact.ttf', '$mac/Impact.ttf']);
      await _loadFont(SheetFonts.text, [
        '$fonts\\arial.ttf', '$fonts\\arialbd.ttf', '$fonts\\ariali.ttf', //
        '$mac/Arial.ttf', '$mac/Arial Bold.ttf', '$mac/Arial Italic.ttf',
      ]);
      await _loadFont(SheetFonts.han, ['$fonts\\simsun.ttc', '$mac/Songti.ttc']);

      final out = Directory('build/preview')..createSync(recursive: true);
      const size = Size(1080, 2340);
      final cases = <String, (DateTime, SheetStyle)>{
        'hom-nay': (DateTime(2026, 12, 16), const SheetStyle()),
        'anh-mau-2007-04-18': (DateTime(2007, 4, 18), const SheetStyle()),
        'chu-nhat-khong-chu-han': (DateTime(2026, 12, 20), const SheetStyle(showHan: false)),
        'tet-2027': (DateTime(2027, 2, 6), const SheetStyle()),
      };
      final reminders = {'nhac-nho': ['08:00 Bé An: 5 trong 1 mũi 2', '16:30 Bố đón con', 'Giỗ ông nội']};
      final withReminders = await renderSheetPng(DateTime(2026, 12, 16), size, reminders: reminders['nhac-nho']!);
      File('${out.path}/nhac-nho.png').writeAsBytesSync(withReminders);
      for (final e in cases.entries) {
        final png = await renderSheetPng(e.value.$1, size, style: e.value.$2);
        File('${out.path}/${e.key}.png').writeAsBytesSync(png);
        expect(png.length, greaterThan(10000));
      }
    });
  });
}
