// Can chi, giờ hoàng đạo và tiết khí.

import 'dart:math' as math;

import 'lunar_calendar.dart';

const List<String> can = ['Giáp', 'Ất', 'Bính', 'Đinh', 'Mậu', 'Kỷ', 'Canh', 'Tân', 'Nhâm', 'Quý'];
const List<String> chi = ['Tý', 'Sửu', 'Dần', 'Mão', 'Thìn', 'Tỵ', 'Ngọ', 'Mùi', 'Thân', 'Dậu', 'Tuất', 'Hợi'];

const List<String> canHan = ['甲', '乙', '丙', '丁', '戊', '己', '庚', '辛', '壬', '癸'];
const List<String> chiHan = ['子', '丑', '寅', '卯', '辰', '巳', '午', '未', '申', '酉', '戌', '亥'];

/// 24 tiết khí, bắt đầu từ Xuân phân (kinh độ mặt trời 0°).
const List<String> tietKhi = [
  'Xuân phân', 'Thanh minh', 'Cốc vũ', 'Lập hạ', 'Tiểu mãn', 'Mang chủng', //
  'Hạ chí', 'Tiểu thử', 'Đại thử', 'Lập thu', 'Xử thử', 'Bạch lộ',
  'Thu phân', 'Hàn lộ', 'Sương giáng', 'Lập đông', 'Tiểu tuyết', 'Đại tuyết',
  'Đông chí', 'Tiểu hàn', 'Đại hàn', 'Lập xuân', 'Vũ thủy', 'Kinh trập',
];

/// Một cặp can chi, lưu bằng chỉ số để dùng được cho cả chữ Việt và chữ Hán.
class CanChi {
  const CanChi(this.canIndex, this.chiIndex);

  final int canIndex;
  final int chiIndex;

  String get vi => '${can[canIndex]} ${chi[chiIndex]}';
  String get han => '${canHan[canIndex]}${chiHan[chiIndex]}';

  @override
  String toString() => vi;
}

int _mod(int a, int n) => ((a % n) + n) % n;

CanChi canChiOfDay(int julianDay) => CanChi(_mod(julianDay + 9, 10), _mod(julianDay + 1, 12));

CanChi canChiOfMonth(int lunarMonth, int lunarYear) =>
    CanChi(_mod(lunarYear * 12 + lunarMonth + 3, 10), _mod(lunarMonth + 1, 12));

CanChi canChiOfYear(int lunarYear) => CanChi(_mod(lunarYear + 6, 10), _mod(lunarYear + 8, 12));

/// Can chi của giờ Tý (giờ đầu tiên) trong ngày.
CanChi canChiOfFirstHour(int julianDay) {
  final dayCan = _mod(julianDay + 9, 10);
  return CanChi((dayCan % 5) * 2, 0);
}

/// Bảng giờ hoàng đạo theo chi của ngày (chi % 6). Ký tự '1' tại vị trí i
/// nghĩa là giờ chi[i] là giờ hoàng đạo.
const List<String> _gioHoangDaoTable = [
  '110100101100', '001101001011', '110011010010', //
  '101100110100', '001011001101', '010010110011',
];

/// Danh sách giờ hoàng đạo trong ngày, ví dụ ['Tý', 'Sửu', 'Mão', ...].
List<String> gioHoangDaoOfDay(int julianDay) {
  final dayChi = _mod(julianDay + 1, 12);
  final pattern = _gioHoangDaoTable[dayChi % 6];
  return [
    for (var i = 0; i < 12; i++)
      if (pattern[i] == '1') chi[i],
  ];
}

/// Tiết khí của ngày (tính lúc 0h giờ địa phương).
String tietKhiOfDay(int julianDay, {double timeZone = vietnamTimeZone}) {
  final rad = sunLongitudeRad(julianDay - 0.5 - timeZone / 24);
  final index = (rad / math.pi * 12).floor() % 24;
  return tietKhi[index];
}
