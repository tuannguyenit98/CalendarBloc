// Vẽ tờ lịch bloc mộc mạc lên Canvas.
//
// Vẽ thẳng bằng Canvas (không qua cây widget) để cùng một đoạn code dùng được:
//  - trong app (CustomPaint) để xem trước,
//  - khi xuất ảnh PNG làm hình nền, kể cả lúc chạy ngầm không có giao diện.

import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart' show listEquals;
import 'package:flutter/painting.dart';
import 'package:flutter/rendering.dart' show CustomPainter;

import 'sheet_data.dart';

/// Tên họ font dùng trên tờ lịch. Khai báo font thật trong pubspec.yaml
/// (Anton cho số, Oswald cho chữ); nếu chưa có, Flutter dùng font hệ thống.
abstract final class SheetFonts {
  static const number = 'SheetNumber';
  static const text = 'SheetText';
  static const han = 'SheetHan';
}

class SheetStyle {
  const SheetStyle({
    this.ink = const Color(0xFFC8471F),
    this.redInk = const Color(0xFFB0221B),
    this.paper = const Color(0xFFF6F0E1),
    this.background = const Color(0xFF5E7F6B),
    this.widthFraction = 0.80,
    this.verticalBias = 0.45,
    this.showHan = true,
    this.showQuote = true,
    this.photoPath,
  });

  /// Mực in ngày thường.
  final Color ink;

  /// Mực in Chủ nhật và ngày lễ.
  final Color redInk;
  final Color paper;

  /// Màu nền phía sau tờ lịch trên màn hình khóa.
  final Color background;

  /// Bề rộng tờ lịch so với bề rộng màn hình.
  final double widthFraction;

  /// Vị trí dọc trong vùng trống giữa đồng hồ và các nút dưới đáy:
  /// 0 = sát đồng hồ, 1 = sát đáy.
  final double verticalBias;

  /// In phần chữ Hán bên phải. Tắt thì cột phải in giờ hoàng đạo và tiết khí.
  final bool showHan;
  final bool showQuote;

  /// Ảnh nền người dùng chọn (đường dẫn file). Có ảnh thì tờ lịch được ghép
  /// lên ảnh này thay cho [background], để màn hình khóa giữ hình nền của họ.
  /// Mỗi lần chọn ảnh mới, file có tên mới nên [cacheKey] cũng đổi.
  final String? photoPath;

  SheetStyle copyWith({
    bool? showHan,
    bool? showQuote,
    double? verticalBias,
    Color? background,
    String? photoPath,
    bool clearPhoto = false,
  }) =>
      SheetStyle(
        ink: ink,
        redInk: redInk,
        paper: paper,
        background: background ?? this.background,
        widthFraction: widthFraction,
        verticalBias: verticalBias ?? this.verticalBias,
        showHan: showHan ?? this.showHan,
        showQuote: showQuote ?? this.showQuote,
        photoPath: clearPhoto ? null : photoPath ?? this.photoPath,
      );

  /// Chuỗi đại diện, dùng để biết ảnh đã vẽ sẵn có cần vẽ lại không.
  String get cacheKey => [
        ink.toARGB32(), redInk.toARGB32(), paper.toARGB32(), background.toARGB32(), //
        widthFraction, verticalBias, showHan, showQuote, photoPath ?? '',
      ].join('_');
}

/// Kích thước tờ lịch trong "đơn vị thiết kế"; mọi tọa độ bên dưới theo đơn vị này.
const double _designW = 300;
const double _designH = 420;

/// Vẽ cả màn hình khóa: nền (ảnh của người dùng hoặc màu đặc) + tờ lịch.
class WallpaperPainter extends CustomPainter {
  WallpaperPainter({required this.data, this.style = const SheetStyle(), this.photo});

  final SheetData data;
  final SheetStyle style;

  /// Ảnh nền đã giải mã từ [SheetStyle.photoPath]. Null thì nền là màu đặc.
  final ui.Image? photo;

  /// Vị trí tờ lịch trên một màn hình kích thước [screen].
  static Rect sheetRect(Size screen, SheetStyle style) {
    // Vùng trống: dưới đồng hồ (~26% chiều cao) và trên các nút đèn pin, camera (~10%).
    final freeTop = screen.height * 0.26;
    final freeBottom = screen.height * 0.90;
    var w = screen.width * style.widthFraction;
    var h = w * _designH / _designW;
    if (h > freeBottom - freeTop) {
      h = freeBottom - freeTop;
      w = h * _designW / _designH;
    }
    final top = freeTop + (freeBottom - freeTop - h) * style.verticalBias.clamp(0.0, 1.0);
    return Rect.fromLTWH((screen.width - w) / 2, top, w, h);
  }

  @override
  void paint(Canvas canvas, Size size) {
    final photo = this.photo;
    if (photo == null) {
      canvas.drawRect(Offset.zero & size, Paint()..color = style.background);
    } else {
      // Phủ kín màn hình, cắt bớt phần thừa ở giữa, giống cách máy đặt hình nền.
      paintImage(canvas: canvas, rect: Offset.zero & size, image: photo, fit: BoxFit.cover);
    }
    final rect = sheetRect(size, style);
    canvas.save();
    canvas.translate(rect.left, rect.top);
    final u = rect.width / _designW;
    canvas.scale(u);
    _SheetDrawer(canvas, data, style, u).draw();
    canvas.restore();
  }

  @override
  bool shouldRepaint(WallpaperPainter old) =>
      old.data.date != data.date ||
      old.style.cacheKey != style.cacheKey ||
      old.photo != photo ||
      !listEquals(old.data.reminders, data.reminders);
}

/// Chỉ vẽ tờ lịch (không nền màn hình khóa), căn giữa trong khung [size].
/// Dùng cho màn hình "Hôm nay" trong app.
class SheetPainter extends CustomPainter {
  SheetPainter({required this.data, this.style = const SheetStyle()});

  final SheetData data;
  final SheetStyle style;

  /// Tỉ lệ rộng/cao của khung nên dùng (có chừa mép giấy xé ở trên và xấp lịch ở dưới).
  static const double aspectRatio = _designW / (_designH + 24);

  @override
  void paint(Canvas canvas, Size size) {
    final u = math.min(size.width / _designW, size.height / (_designH + 24));
    canvas.save();
    canvas.translate((size.width - _designW * u) / 2, (size.height - (_designH + 24) * u) / 2 + 10 * u);
    canvas.scale(u);
    _SheetDrawer(canvas, data, style, u).draw();
    canvas.restore();
  }

  @override
  bool shouldRepaint(SheetPainter old) =>
      old.data.date != data.date || old.style.cacheKey != style.cacheKey || !listEquals(old.data.reminders, data.reminders);
}

class _SheetDrawer {
  _SheetDrawer(this.c, this.data, this.style, this.unit)
      : ink = data.isRedDay ? style.redInk : style.ink;

  final Canvas c;
  final SheetData data;
  final SheetStyle style;

  /// Số pixel cho 1 đơn vị thiết kế (để chỉnh độ mờ của bóng theo kích thước thật).
  final double unit;
  final Color ink;

  void draw() {
    _drawPaperStack();
    _drawTexture();
    _drawOrnaments();
    _drawHeader();
    _drawQuoteOrHoliday();
    _drawLeftColumn();
    _drawCenterColumn();
    if (style.showHan) {
      _drawHanColumn();
    } else {
      _drawInfoColumn();
    }
  }

  // ---------- Giấy ----------

  void _drawPaperStack() {
    const sheet = Rect.fromLTWH(0, 0, _designW, _designH);

    // Bóng đổ nhẹ dưới cả xấp lịch.
    c.drawRRect(
      RRect.fromRectAndRadius(sheet.translate(0, 6).inflate(1), const Radius.circular(4)),
      Paint()
        ..color = const Color(0x55000000)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 6),
    );

    // Các tờ phía sau, lộ ra ở mép dưới.
    final darker = Color.lerp(style.paper, const Color(0xFF8A7F66), 0.22)!;
    final dark = Color.lerp(style.paper, const Color(0xFF8A7F66), 0.12)!;
    c.drawRect(const Rect.fromLTWH(4, 8, _designW - 8, _designH), Paint()..color = darker);
    c.drawRect(const Rect.fromLTWH(2, 4, _designW - 4, _designH), Paint()..color = dark);

    // Tờ hôm nay.
    c.drawRect(sheet, Paint()..color = style.paper);

    // Mép giấy của tờ hôm qua bị xé dở, dính ở trên cùng.
    final stub = Path()..moveTo(6, -9);
    stub.lineTo(_designW - 6, -9);
    stub.lineTo(_designW - 6, -2);
    final rnd = math.Random(data.lunar.julianDay);
    for (var x = _designW - 6; x > 6; x -= 5) {
      stub.lineTo(x, -2 + rnd.nextDouble() * 3);
    }
    stub.lineTo(6, -2);
    stub.close();
    c.drawPath(stub, Paint()..color = Color.lerp(style.paper, const Color(0xFFFFFFFF), 0.35)!);
    c.drawPath(
      stub,
      Paint()
        ..color = const Color(0x22000000)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 0.4,
    );
  }

  void _drawTexture() {
    // Đốm và sợi giấy, cố định theo ngày để ảnh không đổi khi vẽ lại.
    final rnd = math.Random(data.lunar.julianDay * 31);
    final dot = Paint();
    for (var i = 0; i < 700; i++) {
      dot.color = const Color(0xFF6B5A3A).withValues(alpha: 0.025 + rnd.nextDouble() * 0.05);
      c.drawCircle(
        Offset(rnd.nextDouble() * _designW, rnd.nextDouble() * _designH),
        0.25 + rnd.nextDouble() * 0.6,
        dot,
      );
    }
    final fiber = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 0.25;
    for (var i = 0; i < 40; i++) {
      fiber.color = const Color(0xFF6B5A3A).withValues(alpha: 0.05);
      final x = rnd.nextDouble() * _designW, y = rnd.nextDouble() * _designH;
      c.drawLine(Offset(x, y), Offset(x + rnd.nextDouble() * 8 - 4, y + rnd.nextDouble() * 4 - 2), fiber);
    }
  }

  /// Hoa văn góc kiểu lịch bloc in: dây leo uốn lượn dọc mép, lá mây nhỏ mọc hai bên,
  /// cụm mây ở góc và tay ngang có móc cuộn. Bên trái cao hơn, bên phải thấp hơn một chút.
  void _drawOrnaments() {
    const k = 1.25;
    c.save();
    c.translate(5, 7);
    c.scale(k, k);
    _cornerOrnament(142 / k);
    c.restore();
    c.save();
    c.translate(_designW - 5, 30);
    c.scale(-k, k);
    _cornerOrnament(162 / k);
    c.restore();
  }

  /// Một hoa văn góc hình chữ L, gốc ở góc trên: x hướng vào trong tờ lịch, y hướng xuống.
  /// [length] là chiều dài nhánh dọc.
  void _cornerOrnament(double length) {
    final l = length;

    // Tay ngang: dây lượn sóng vươn vào trong, cuối có móc cuộn.
    final arm = Path()
      ..moveTo(9, 13)
      ..cubicTo(17, 3, 26, 14, 35, 8)
      ..cubicTo(40, 4, 46, 4, 46, 10);
    _ribbon(arm, 2.8, 1.8);
    _ribbon(_spiral(const Offset(43, 11.5), 3.4, startAngle: -0.3, turns: 1.3), 1.8, 0.5);
    _comma(const Offset(23, 9), 4.5, math.pi * 0.45, width: 3.6);
    _cloudLeaf(const Offset(29, 10.5), math.pi * 0.3, 7.5);
    _comma(const Offset(36, 7), 3.0, -math.pi * 0.6, width: 2.6, clockwise: false);

    // Hai dây leo đan nhau chạy dọc mép (dây chính và dây phụ lệch pha).
    final step = (l - 14) / 4;
    final main = Path()..moveTo(9, 13);
    final thin = Path()..moveTo(12, 20);
    for (var k = 0; k < 4; k++) {
      final y = 13 + k * step;
      final dx = k.isEven ? 1.0 : -1.0;
      main.cubicTo(9 - 9 * dx, y + step * 0.35, 9 + 9 * dx, y + step * 0.65, 9, y + step);
      if (k < 3) thin.cubicTo(11 + 8 * dx, y + 7 + step * 0.35, 11 - 8 * dx, y + 7 + step * 0.65, 11, y + 7 + step);
    }
    _ribbon(main, 2.8, 1.8);
    _ribbon(thin, 1.4, 0.8);

    // Cụm mây ở góc: hai móc cuộn to ôm một cụm lá.
    _comma(const Offset(14, 9), 5.5, math.pi * 1.1, width: 4.2);
    _comma(const Offset(8, 21), 4.5, math.pi * 1.6, width: 3.6, clockwise: false);
    _cloudLeaf(const Offset(13, 15), math.pi * 0.27, 12);

    // Dọc dây: móc cuộn và lá mây xen hai bên, bên trong to hơn.
    for (var k = 0; k < 4; k++) {
      final y = 13 + (k + 0.5) * step;
      final r = 5.2 - k * 0.5;
      if (k.isEven) {
        _comma(Offset(13, y - 4), r, -math.pi * 0.35, width: 4.0);
        _cloudLeaf(Offset(13, y + 2), math.pi * 0.22, 9.5 - k * 0.6);
        _comma(Offset(6, y + 6), r * 0.7, math.pi * 0.9, width: 2.8, clockwise: false);
      } else {
        _comma(Offset(5, y - 4), r * 0.75, math.pi * 1.2, width: 3.0, clockwise: false);
        _cloudLeaf(Offset(12, y + 1), math.pi * 0.1, 8 - k * 0.5);
        _comma(Offset(13, y + 8), r * 0.8, -math.pi * 0.2, width: 3.2);
      }
    }

    // Đuôi: móc cuộn vào trong và một lá nhỏ.
    _ribbon(_spiral(Offset(13.5, l - 2), 4.5, startAngle: math.pi, turns: 1.3, clockwise: false), 1.9, 0.5);
    _leaf(Offset(9, l - 4), Offset(2, l + 6), 3.5, curl: -1, vein: false);
  }

  /// Móc cuộn hình dấu phẩy: đầu tròn mập ở [head], đuôi thuôn và cuộn tròn,
  /// hướng ra theo góc [angle] (radian), bán kính cuộn [r].
  void _comma(Offset head, double r, double angle, {double width = 3.5, bool clockwise = true}) {
    final center = head - Offset(math.cos(angle), math.sin(angle)) * r;
    _ribbon(_spiral(center, r, startAngle: angle, turns: 1.05, clockwise: clockwise), width, 0.5);
  }

  /// Cụm ba lá mây mập tỏa từ [at] theo hướng [angle] (radian), lá giữa dài [size].
  void _cloudLeaf(Offset at, double angle, double size) {
    Offset dir(double a) => Offset(math.cos(a), math.sin(a));
    _leaf(at, at + dir(angle) * size, size * 0.5, curl: 1, vein: false);
    _leaf(at, at + dir(angle - 0.8) * size * 0.68, size * 0.36, curl: -1, vein: false);
    _leaf(at, at + dir(angle + 0.8) * size * 0.68, size * 0.36, curl: 1, vein: false);
  }

  /// Vẽ dải băng thuôn dần dọc theo [path] (rộng [w0] ở đầu, [w1] ở cuối).
  /// [hollow] khoét lõi màu giấy để giống nét khắc của hoa văn in.
  void _ribbon(Path path, double w0, double w1, {bool hollow = false}) {
    final fill = Paint()..color = ink;
    final core = Paint()..color = style.paper;
    for (final m in path.computeMetrics()) {
      Path band(double scale) {
        final left = <Offset>[], right = <Offset>[];
        final n = math.max(12, (m.length / 1.2).ceil());
        for (var i = 0; i <= n; i++) {
          final t = i / n;
          final tan = m.getTangentForOffset(m.length * t);
          if (tan == null) continue;
          final half = (w0 + (w1 - w0) * t) * scale / 2;
          final normal = Offset(-tan.vector.dy, tan.vector.dx);
          left.add(tan.position + normal * half);
          right.add(tan.position - normal * half);
        }
        return Path()..addPolygon([...left, ...right.reversed], true);
      }

      c.drawPath(band(1), fill);
      // Đầu tròn để nét liền mạch như vẽ bút.
      final start = m.getTangentForOffset(0)!.position;
      c.drawCircle(start, w0 / 2, fill);
      if (hollow) c.drawPath(band(0.36), core);
    }
  }

  /// Đường xoắn ốc bắt đầu ở bán kính [r] (góc [startAngle]) và cuộn dần vào tâm [center].
  Path _spiral(Offset center, double r, {double startAngle = 0, double turns = 1.5, bool clockwise = true}) {
    final path = Path();
    const steps = 48;
    final dir = clockwise ? 1.0 : -1.0;
    for (var i = 0; i <= steps; i++) {
      final t = i / steps;
      final a = startAngle + dir * t * turns * 2 * math.pi;
      final rr = r * (1 - 0.82 * t);
      final p = center + Offset(math.cos(a), math.sin(a)) * rr;
      i == 0 ? path.moveTo(p.dx, p.dy) : path.lineTo(p.dx, p.dy);
    }
    return path;
  }

  /// Lá cong từ [base] tới [tip], bụng rộng [width]; [curl] là chiều cong của chóp lá (1 hoặc -1).
  /// Có gân lá màu giấy ở giữa cho giống nét in.
  void _leaf(Offset base, Offset tip, double width, {double curl = 1, bool vein = true}) {
    final d = tip - base;
    final n = Offset(-d.dy, d.dx) / d.distance;
    final belly = n * width * curl;
    final leaf = Path()
      ..moveTo(base.dx, base.dy)
      ..cubicTo(
        (base + d * 0.25 + belly).dx, (base + d * 0.25 + belly).dy,
        (base + d * 0.8 + belly * 0.9).dx, (base + d * 0.8 + belly * 0.9).dy,
        tip.dx, tip.dy,
      )
      ..cubicTo(
        (base + d * 0.7 - belly * 0.15).dx, (base + d * 0.7 - belly * 0.15).dy,
        (base + d * 0.3 - belly * 0.35).dx, (base + d * 0.3 - belly * 0.35).dy,
        base.dx, base.dy,
      )
      ..close();
    c.drawPath(leaf, Paint()..color = ink);
    if (!vein) return;
    final veinPath = Path()
      ..moveTo((base + d * 0.15).dx, (base + d * 0.15).dy)
      ..quadraticBezierTo(
        (base + d * 0.5 + belly * 0.45).dx, (base + d * 0.5 + belly * 0.45).dy,
        (base + d * 0.82 + belly * 0.3).dx, (base + d * 0.82 + belly * 0.3).dy,
      );
    c.drawPath(
      veinPath,
      Paint()
        ..color = style.paper
        ..style = PaintingStyle.stroke
        ..strokeWidth = math.max(0.5, width * 0.14)
        ..strokeCap = StrokeCap.round,
    );
  }

  // ---------- Chữ ----------

  void _drawHeader() {
    _text(data.monthVi, x: 150, y: 16, size: 17, weight: FontWeight.w700, maxWidth: 170);
    _text(data.monthEn, x: 150, y: 37, size: 11, weight: FontWeight.w600, maxWidth: 170);
    _text(
      '${data.date.day}',
      x: 150,
      y: 128,
      size: 150,
      family: SheetFonts.number,
      weight: FontWeight.w400,
      maxWidth: 230,
      centerVertically: true,
      height: 1.0,
      // Kéo hai chữ số lại gần nhau như số in trên lịch bloc.
      letterSpacing: -9,
    );
  }

  void _drawQuoteOrHoliday() {
    if (data.reminders.isNotEmpty) {
      _drawReminders();
      return;
    }
    if (data.holiday != null) {
      _text(data.holiday!.toUpperCase(), x: 150, y: 214, size: 14, weight: FontWeight.w700, maxWidth: 250);
      return;
    }
    if (!style.showQuote) return;
    final h = _paragraph(data.quote.text, x: 150, y: 206, size: 10, width: 252);
    _text(data.quote.source, x: 272, y: 206 + h + 2, size: 9, align: TextAlign.right, italic: true);
  }

  /// Dải nhắc nhở của gia đình, như ghi tay vào ô trên tờ lịch.
  void _drawReminders() {
    final lines = <String>[
      if (data.holiday != null) data.holiday!.toUpperCase(),
      ...data.reminders,
    ];
    const maxLines = 2;
    final shown = lines.take(maxLines).toList();
    if (lines.length > maxLines) {
      shown[maxLines - 1] = '${shown[maxLines - 1]}  (+${lines.length - maxLines} việc)';
    }
    final box = RRect.fromRectAndRadius(const Rect.fromLTRB(18, 204, 282, 248), const Radius.circular(4));
    c.drawRRect(box, Paint()..color = ink.withValues(alpha: 0.07));
    c.drawRRect(
      box,
      Paint()
        ..color = ink
        ..style = PaintingStyle.stroke
        ..strokeWidth = 0.8,
    );
    for (var i = 0; i < shown.length; i++) {
      _text('• ${shown[i]}', x: 28, y: 210 + i * 18.0, size: 11.5, weight: FontWeight.w700, align: TextAlign.left, maxWidth: 246);
    }
  }

  static const double _bottomTop = 262;

  void _drawLeftColumn() {
    const x = 16.0, w = 92.0, y0 = _bottomTop;
    _text(data.weekdayVi, x: x, y: y0, size: 21, weight: FontWeight.w700, align: TextAlign.left, maxWidth: w);
    _text(data.weekdayEn, x: x, y: y0 + 25, size: 10.5, weight: FontWeight.w700, align: TextAlign.left, maxWidth: w);
    _text(data.lunarMonthLine, x: x, y: y0 + 43, size: 9.5, weight: FontWeight.w600, align: TextAlign.left, maxWidth: w);
    _text(data.lunarYearLine, x: x, y: y0 + 55, size: 9.5, weight: FontWeight.w600, align: TextAlign.left, maxWidth: w);
    _text(
      '${data.lunar.day}',
      x: x + 30,
      y: y0 + 68,
      size: 38,
      family: SheetFonts.number,
      height: 1.0,
      maxWidth: w,
    );
    _text(data.firstHourLine, x: x, y: y0 + 110, size: 8.5, weight: FontWeight.w600, align: TextAlign.left, maxWidth: w);
    _text(data.dayCanChiLine, x: x, y: y0 + 121, size: 8.5, weight: FontWeight.w600, align: TextAlign.left, maxWidth: w);
    _text(data.monthCanChiLine, x: x, y: y0 + 132, size: 8.5, weight: FontWeight.w600, align: TextAlign.left, maxWidth: w);
  }

  void _drawCenterColumn() {
    const y0 = _bottomTop;
    _text('福', x: 156, y: y0 + 24, size: 60, family: SheetFonts.han, weight: FontWeight.w700, height: 1.0);
    _text('${data.date.year}', x: 156, y: y0 + 118, size: 21, weight: FontWeight.w700);
  }

  void _drawHanColumn() {
    const x = 244.0, w = 92.0, y0 = _bottomTop;
    _text(data.weekdayHan, x: x, y: y0 + 2, size: 17, family: SheetFonts.han, maxWidth: w);
    _text(data.hanYearMonthLine, x: x, y: y0 + 28, size: 10, family: SheetFonts.han, maxWidth: w);
    _text(data.hanMonthCanChi, x: x, y: y0 + 43, size: 10, family: SheetFonts.han, maxWidth: w);
    _text(data.hanDay, x: x, y: y0 + 62, size: 22, family: SheetFonts.han, maxWidth: w);
    _text(data.hanDayCanChi, x: x, y: y0 + 94, size: 9.5, family: SheetFonts.han, maxWidth: w);
    _text('Tiết ${data.tietKhi}', x: x, y: y0 + 118, size: 9, weight: FontWeight.w600, maxWidth: w);
  }

  void _drawInfoColumn() {
    const x = 244.0, w = 92.0, y0 = _bottomTop;
    _text('GIỜ HOÀNG ĐẠO', x: x, y: y0 + 2, size: 9.5, weight: FontWeight.w700, maxWidth: w);
    final hours = data.gioHoangDao;
    for (var i = 0; i < hours.length; i += 2) {
      final line = hours.sublist(i, math.min(i + 2, hours.length)).join(', ');
      _text(line, x: x, y: y0 + 18 + i * 7.0, size: 10, weight: FontWeight.w600, maxWidth: w);
    }
    _text('TIẾT KHÍ', x: x, y: y0 + 82, size: 9.5, weight: FontWeight.w700, maxWidth: w);
    _text(data.tietKhi.toUpperCase(), x: x, y: y0 + 96, size: 11, weight: FontWeight.w700, maxWidth: w);
  }

  // ---------- Tiện ích vẽ chữ ----------

  TextStyle _style(double size, String family, FontWeight weight, double height, bool italic) => TextStyle(
        color: ink,
        fontSize: size,
        fontFamily: family,
        fontWeight: weight,
        height: height,
        fontStyle: italic ? FontStyle.italic : FontStyle.normal,
        // Số ngày to: dùng chữ số rộng hẹp theo nét (số 1 hẹp hơn số 6), tránh khe hở
        // giữa hai chữ số khi font mặc định có chữ số cùng bề rộng (như Roboto).
        fontFeatures: family == SheetFonts.number ? const [FontFeature.proportionalFigures()] : null,
      );

  /// Vẽ một dòng chữ. [x] là tâm (center), mép trái (left) hoặc mép phải (right)
  /// tùy [align]. Nếu rộng hơn [maxWidth], chữ được ép hẹp lại theo chiều ngang,
  /// giống kiểu chữ ép trên lịch in.
  void _text(
    String s, {
    required double x,
    required double y,
    required double size,
    String family = SheetFonts.text,
    FontWeight weight = FontWeight.w400,
    TextAlign align = TextAlign.center,
    double? maxWidth,
    double height = 1.15,
    bool italic = false,
    bool centerVertically = false,
    double? letterSpacing,
  }) {
    final tp = TextPainter(
      text: TextSpan(text: s, style: _style(size, family, weight, height, italic).copyWith(letterSpacing: letterSpacing)),
      textDirection: TextDirection.ltr,
      maxLines: 1,
    )..layout();
    // Khoảng cách chữ cũng bị cộng sau chữ cuối; bỏ phần đó để căn giữa đúng.
    final textW = tp.width - (letterSpacing ?? 0);
    final sx = (maxWidth != null && textW > maxWidth) ? maxWidth / textW : 1.0;
    final w = textW * sx;
    final left = switch (align) {
      TextAlign.left || TextAlign.start => x,
      TextAlign.right || TextAlign.end => x - w,
      _ => x - w / 2,
    };
    final top = centerVertically ? y - tp.height / 2 : y;
    c.save();
    c.translate(left, top);
    c.scale(sx, 1);
    tp.paint(c, Offset.zero);
    c.restore();
    tp.dispose();
  }

  /// Vẽ đoạn văn nhiều dòng, căn giữa quanh [x]. Trả về chiều cao đã vẽ.
  double _paragraph(String s, {required double x, required double y, required double size, required double width}) {
    final tp = TextPainter(
      text: TextSpan(text: s, style: _style(size, SheetFonts.text, FontWeight.w400, 1.3, false)),
      textDirection: TextDirection.ltr,
      textAlign: TextAlign.center,
      maxLines: 3,
      ellipsis: '…',
    )..layout(maxWidth: width);
    tp.paint(c, Offset(x - width / 2 + (width - tp.width) / 2, y));
    final h = tp.height;
    tp.dispose();
    return h;
  }
}

/// Vẽ màn hình khóa có tờ lịch thành ảnh PNG kích thước [sizePx] (pixel thật).
Future<ui.Image> renderWallpaperImage(SheetData data, Size sizePx,
    {SheetStyle style = const SheetStyle(), ui.Image? photo}) {
  final recorder = ui.PictureRecorder();
  final canvas = Canvas(recorder, Offset.zero & sizePx);
  WallpaperPainter(data: data, style: style, photo: photo).paint(canvas, sizePx);
  final picture = recorder.endRecording();
  return picture.toImage(sizePx.width.round(), sizePx.height.round()).whenComplete(picture.dispose);
}
