// Tab "Hình nền": xem trước màn hình khóa, chỉnh kiểu tờ lịch, đặt hình nền.

import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

import '../data/models.dart';
import '../platform/platform_bridge.dart';
import '../sheet/sheet_data.dart';
import '../sheet/sheet_painter.dart';
import '../sheet/sheet_renderer.dart';
import 'app_sync.dart';

const _backgrounds = [Color(0xFF5E7F6B), Color(0xFF2C2C2A), Color(0xFF8A6A4F), Color(0xFF3C5A7A), Color(0xFFE8E2D4)];

class WallpaperPage extends StatefulWidget {
  const WallpaperPage({super.key});

  @override
  State<WallpaperPage> createState() => _WallpaperPageState();
}

class _WallpaperPageState extends State<WallpaperPage> {
  bool _dailyEnabled = false;
  bool _busy = false;
  String? _status;
  double? _bias;

  /// Ảnh nền đã giải mã để xem trước, và đường dẫn của nó.
  ui.Image? _photo;
  String? _photoFor;

  @override
  void initState() {
    super.initState();
    if (Platform.isAndroid) {
      PlatformBridge.isDailyEnabled().then((v) {
        if (mounted) setState(() => _dailyEnabled = v);
      });
    }
  }

  @override
  void dispose() {
    _photo?.dispose();
    super.dispose();
  }

  /// Nạp lại ảnh xem trước khi người dùng đổi hoặc bỏ ảnh nền.
  void _syncPreviewPhoto(SheetStyle style) {
    if (style.photoPath == _photoFor) return;
    _photoFor = style.photoPath;
    loadSheetPhoto(style).then((img) {
      if (!mounted || _photoFor != style.photoPath) {
        img?.dispose();
        return;
      }
      setState(() {
        _photo?.dispose();
        _photo = img;
      });
    });
  }

  Future<void> _pickPhoto() async {
    final store = StoreScope.read(context);
    try {
      // Giới hạn kích thước để vẽ nhanh và đỡ tốn bộ nhớ; vẫn nét hơn màn hình điện thoại.
      final picked = await ImagePicker().pickImage(
        source: ImageSource.gallery,
        maxWidth: 3000,
        maxHeight: 3000,
        imageQuality: 92,
      );
      if (picked == null) return;
      await store.setSheetPhoto(picked.path);
      if (mounted) setState(() => _status = 'Đã chọn ảnh nền. Bấm "Đặt làm hình nền" để áp dụng ngay.');
    } catch (e) {
      if (mounted) setState(() => _status = 'Không chọn được ảnh: $e');
    }
  }

  Future<void> _applyNow() async {
    final store = StoreScope.read(context);
    setState(() => _busy = true);
    try {
      final size = await PlatformBridge.screenSizePx();
      final today = DateTime.now();
      final png = await renderSheetPng(today, size,
          style: store.sheetStyle, reminders: store.sheetRemindersFor(today));
      await PlatformBridge.setLockWallpaper(png);
      setState(() => _status = 'Đã đặt tờ lịch hôm nay làm hình nền màn hình khóa.');
    } catch (e) {
      setState(() => _status = 'Không đặt được hình nền: $e');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _toggleDaily(bool on) async {
    if (on) {
      await PlatformBridge.enableDaily();
      if (mounted) await _showVendorTips();
    } else {
      await PlatformBridge.disableDaily();
    }
    setState(() => _dailyEnabled = on);
  }

  Future<void> _showVendorTips() async {
    final maker = (await PlatformBridge.manufacturer()).toLowerCase();
    final tip = switch (maker) {
      'xiaomi' || 'redmi' || 'poco' =>
        'Máy Xiaomi: vào Cài đặt > Ứng dụng > Lịch Bloc, bật "Tự khởi chạy" và chọn "Không hạn chế" ở mục Tiết kiệm pin. '
            'Tắt "Hình nền động/Carousel" ở màn hình khóa để không bị ghi đè.',
      'oppo' || 'realme' || 'oneplus' =>
        'Máy Oppo/Realme: vào Cài đặt > Pin > Lịch Bloc, cho phép "Hoạt động nền" và "Tự khởi chạy".',
      'vivo' => 'Máy Vivo: vào Cài đặt > Pin > Mức tiêu thụ nền cao, bật cho Lịch Bloc.',
      'samsung' =>
        'Máy Samsung: vào Cài đặt > Pin > Giới hạn sử dụng nền, bỏ Lịch Bloc khỏi "Ứng dụng ngủ". '
            'Tắt "Dịch vụ hình nền động" nếu đang dùng.',
      _ => 'Nếu tờ lịch không tự đổi lúc 0h, hãy cho phép Lịch Bloc chạy nền trong phần cài đặt pin.',
    };
    if (!mounted) return;
    await showDialog<void>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Để tờ lịch tự đổi mỗi ngày'),
        content: Text(tip),
        actions: [TextButton(onPressed: () => Navigator.pop(context), child: const Text('Đã hiểu'))],
      ),
    );
  }

  void _showIosGuide() {
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (context) => const Padding(
        padding: EdgeInsets.fromLTRB(24, 0, 24, 32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Đặt tờ lịch lên màn hình khóa (iPhone)', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w600)),
            SizedBox(height: 12),
            Text('1. Mở ứng dụng Phím tắt, chọn tab Tự động hóa, bấm "+".'),
            Text('2. Chọn "Thời gian trong ngày", đặt 0:01, lặp lại Hằng ngày, chọn "Chạy ngay".'),
            Text('3. Thêm tác vụ "Tạo tờ lịch hôm nay" của Lịch Bloc.'),
            Text('4. Thêm tác vụ "Đặt hình nền", chọn Màn hình khóa, tắt "Hiển thị bản xem trước".'),
            Text('5. Bấm Xong. Từ mai, màn hình khóa tự đổi tờ lịch lúc 0:01.'),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final store = StoreScope.of(context);
    final style = store.sheetStyle;
    final today = dateOnly(DateTime.now());
    final previewStyle = _bias == null ? style : style.copyWith(verticalBias: _bias);
    final data = SheetData.forDate(today, reminders: store.sheetRemindersFor(today));
    _syncPreviewPhoto(style);
    final hasPhoto = style.photoPath != null;

    return Scaffold(
      appBar: AppBar(title: const Text('Hình nền màn hình khóa')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 32),
        children: [
          Center(
            child: Container(
              width: 220,
              decoration: BoxDecoration(
                border: Border.all(color: const Color(0xFF2C2C2A), width: 6),
                borderRadius: BorderRadius.circular(28),
              ),
              clipBehavior: Clip.antiAlias,
              child: AspectRatio(
                aspectRatio: 9 / 19.5,
                child: CustomPaint(painter: WallpaperPainter(data: data, style: previewStyle, photo: _photo)),
              ),
            ),
          ),
          const SizedBox(height: 12),
          SwitchListTile(
            title: const Text('In nhắc nhở trong ngày lên tờ lịch'),
            value: store.remindersOnSheet,
            onChanged: store.setRemindersOnSheet,
          ),
          SwitchListTile(
            title: const Text('In phần chữ Hán'),
            subtitle: const Text('Tắt thì in giờ hoàng đạo và tiết khí'),
            value: style.showHan,
            onChanged: (v) => store.setSheetStyle(style.copyWith(showHan: v)),
          ),
          SwitchListTile(
            title: const Text('In ca dao, tục ngữ'),
            value: style.showQuote,
            onChanged: (v) => store.setSheetStyle(style.copyWith(showQuote: v)),
          ),
          ListTile(
            title: const Text('Vị trí tờ lịch'),
            subtitle: Slider(
              value: _bias ?? style.verticalBias,
              onChanged: (v) => setState(() => _bias = v),
              onChangeEnd: (v) {
                store.setSheetStyle(style.copyWith(verticalBias: v));
                setState(() => _bias = null);
              },
            ),
          ),
          ListTile(
            title: const Text('Ảnh nền'),
            subtitle: Text(hasPhoto
                ? 'Tờ lịch được đặt lên ảnh của bạn, phần còn lại giữ nguyên ảnh.'
                : 'Chọn ảnh đang làm hình nền để giữ nguyên nó, chỉ thêm tờ lịch lên trên.'),
            trailing: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (hasPhoto)
                  IconButton(
                    tooltip: 'Bỏ ảnh, dùng màu nền',
                    icon: const Icon(Icons.delete_outline),
                    onPressed: store.clearSheetPhoto,
                  ),
                TextButton(onPressed: _pickPhoto, child: Text(hasPhoto ? 'Đổi ảnh' : 'Chọn ảnh')),
              ],
            ),
          ),
          if (!hasPhoto)
            ListTile(
              title: const Text('Màu nền'),
              subtitle: Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Wrap(
                  spacing: 10,
                  children: [
                    for (final c in _backgrounds)
                      GestureDetector(
                        onTap: () => store.setSheetStyle(style.copyWith(background: c)),
                        child: CircleAvatar(
                          radius: 16,
                          backgroundColor: c,
                          child: c.toARGB32() == style.background.toARGB32()
                              ? Icon(Icons.check, size: 18, color: c.computeLuminance() > 0.5 ? Colors.black : Colors.white)
                              : null,
                        ),
                      ),
                  ],
                ),
              ),
            ),
          const SizedBox(height: 8),
          if (Platform.isAndroid) ...[
            FilledButton.icon(
              onPressed: _busy ? null : _applyNow,
              icon: const Icon(Icons.lock_outline),
              label: const Text('Đặt làm hình nền màn hình khóa'),
            ),
            SwitchListTile(
              title: const Text('Tự đổi tờ lịch lúc 0h'),
              subtitle: const Text('Ảnh được vẽ sẵn cho 14 ngày tới mỗi khi mở app'),
              value: _dailyEnabled,
              onChanged: _toggleDaily,
            ),
          ] else
            FilledButton.icon(
              onPressed: _showIosGuide,
              icon: const Icon(Icons.auto_awesome),
              label: const Text('Hướng dẫn tạo Phím tắt'),
            ),
          if (_status != null)
            Padding(
              padding: const EdgeInsets.only(top: 12),
              child: Text(_status!, textAlign: TextAlign.center),
            ),
        ],
      ),
    );
  }
}
