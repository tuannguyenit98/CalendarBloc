// Xuất tờ lịch ra PNG và vẽ sẵn ảnh cho nhiều ngày tới.
//
// Ý tưởng: khi app đang mở, vẽ sẵn ảnh cho N ngày tới vào thư mục sheets/.
// Lúc 0h, code native (Android WorkManager / iOS App Intent) chỉ việc lấy ảnh
// của hôm nay, không cần chạy Flutter. Nếu chưa có ảnh (người dùng lâu không
// mở app), native mới khởi động Flutter chạy ngầm để vẽ (xem background.dart).

import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/painting.dart';

import 'sheet_data.dart';
import 'sheet_painter.dart';

/// Giải mã ảnh nền người dùng chọn. Trả null nếu không có ảnh hoặc file đã mất
/// (khi đó tờ lịch dùng màu nền).
Future<ui.Image?> loadSheetPhoto(SheetStyle style) async {
  final path = style.photoPath;
  if (path == null) return null;
  final file = File(path);
  if (!await file.exists()) return null;
  try {
    final codec = await ui.instantiateImageCodec(await file.readAsBytes());
    try {
      return (await codec.getNextFrame()).image;
    } finally {
      codec.dispose();
    }
  } catch (_) {
    return null;
  }
}

/// Vẽ tờ lịch của [date] thành PNG cả màn hình. Truyền [photo] đã giải mã sẵn
/// khi vẽ nhiều ngày liền; nếu không, ảnh nền trong [style] được tự nạp.
Future<Uint8List> renderSheetPng(
  DateTime date,
  Size sizePx, {
  SheetStyle style = const SheetStyle(),
  List<String> reminders = const [],
  ui.Image? photo,
}) async {
  final ownPhoto = photo == null ? await loadSheetPhoto(style) : null;
  try {
    final image = await renderWallpaperImage(SheetData.forDate(date, reminders: reminders), sizePx,
        style: style, photo: photo ?? ownPhoto);
    try {
      final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
      if (bytes == null) throw StateError('Không xuất được PNG');
      return bytes.buffer.asUint8List();
    } finally {
      image.dispose();
    }
  } finally {
    ownPhoto?.dispose();
  }
}

/// Tăng số này mỗi khi đổi cách vẽ tờ lịch, để ảnh đã vẽ sẵn được vẽ lại sau khi cập nhật app.
const int sheetDrawingVersion = 2;

/// Tên file ảnh của một ngày: yyyy-MM-dd.png. Native đọc đúng tên này.
String sheetFileName(DateTime d) =>
    '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}.png';

class SheetCache {
  SheetCache(this.directory);

  final Directory directory;

  File _styleFile() => File('${directory.path}/style.txt');

  /// Vẽ sẵn ảnh cho [days] ngày kể từ hôm nay. Ảnh cũ hơn hôm nay bị xóa.
  /// Đổi kiểu tờ lịch hoặc kích thước màn hình thì vẽ lại toàn bộ.
  Future<int> fill({
    required Size sizePx,
    SheetStyle style = const SheetStyle(),
    int days = 14,
    DateTime? from,
    List<String> Function(DateTime day)? remindersFor,
  }) async {
    await directory.create(recursive: true);
    final now = from ?? DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final dayList = [for (var i = 0; i < days; i++) DateTime(today.year, today.month, today.day + i)];
    final reminders = {for (final d in dayList) d: remindersFor?.call(d) ?? const <String>[]};

    // Đổi kiểu tờ lịch, kích thước màn hình hoặc nhắc nhở thì vẽ lại toàn bộ.
    final remindersKey = reminders.entries.map((e) => '${e.key.day}:${e.value.join('|')}').join(';').hashCode;
    final key = 'v$sheetDrawingVersion:${style.cacheKey}@${sizePx.width.round()}x${sizePx.height.round()}#$remindersKey';
    final styleFile = _styleFile();
    final oldKey = await styleFile.exists() ? await styleFile.readAsString() : null;
    final redrawAll = oldKey != key;
    final keep = <String>{};
    var rendered = 0;
    ui.Image? photo;
    try {
      for (final day in dayList) {
        final name = sheetFileName(day);
        keep.add(name);
        final file = File('${directory.path}/$name');
        if (!redrawAll && await file.exists()) continue;
        // Giải mã ảnh nền một lần, dùng chung cho mọi ngày cần vẽ.
        photo ??= await loadSheetPhoto(style);
        final png = await renderSheetPng(day, sizePx, style: style, reminders: reminders[day]!, photo: photo);
        await file.writeAsBytes(png, flush: true);
        rendered++;
      }
    } finally {
      photo?.dispose();
    }
    await styleFile.writeAsString(key);

    // Dọn ảnh của những ngày đã qua.
    await for (final entity in directory.list()) {
      final name = entity.uri.pathSegments.last;
      if (entity is File && name.endsWith('.png') && !keep.contains(name)) {
        final dayPart = name.replaceAll('.png', '');
        if (dayPart.compareTo(sheetFileName(today).replaceAll('.png', '')) < 0) {
          await entity.delete();
        }
      }
    }
    return rendered;
  }
}
