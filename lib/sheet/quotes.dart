// Câu in dưới số ngày. Chỉ dùng ca dao, tục ngữ (văn học dân gian) hoặc
// tác giả đã hết thời hạn bảo hộ bản quyền. Không chép từ lịch đang bán.

class Quote {
  const Quote(this.text, this.source);
  final String text;
  final String source;
}

const List<Quote> quotes = [
  Quote('Công cha như núi Thái Sơn, nghĩa mẹ như nước trong nguồn chảy ra.', 'Ca dao'),
  Quote('Uống nước nhớ nguồn.', 'Tục ngữ'),
  Quote('Một cây làm chẳng nên non, ba cây chụm lại nên hòn núi cao.', 'Ca dao'),
  Quote('Có công mài sắt, có ngày nên kim.', 'Tục ngữ'),
  Quote('Lá lành đùm lá rách.', 'Tục ngữ'),
  Quote('Ăn quả nhớ kẻ trồng cây.', 'Tục ngữ'),
  Quote('Nhiễu điều phủ lấy giá gương, người trong một nước phải thương nhau cùng.', 'Ca dao'),
  Quote('Anh em như thể tay chân, rách lành đùm bọc, dở hay đỡ đần.', 'Ca dao'),
  Quote('Không thầy đố mày làm nên.', 'Tục ngữ'),
  Quote('Đi một ngày đàng, học một sàng khôn.', 'Tục ngữ'),
  Quote('Thuận vợ thuận chồng, tát biển Đông cũng cạn.', 'Tục ngữ'),
  Quote('Một con ngựa đau, cả tàu bỏ cỏ.', 'Tục ngữ'),
  Quote('Bầu ơi thương lấy bí cùng, tuy rằng khác giống nhưng chung một giàn.', 'Ca dao'),
  Quote('Ai ơi bưng bát cơm đầy, dẻo thơm một hạt, đắng cay muôn phần.', 'Ca dao'),
  Quote('Muốn sang thì bắc cầu kiều, muốn con hay chữ thì yêu lấy thầy.', 'Ca dao'),
  Quote('Tốt gỗ hơn tốt nước sơn.', 'Tục ngữ'),
  Quote('Học ăn, học nói, học gói, học mở.', 'Tục ngữ'),
  Quote('Chim có tổ, người có tông.', 'Tục ngữ'),
  Quote('Gần mực thì đen, gần đèn thì rạng.', 'Tục ngữ'),
  Quote('Một điều nhịn, chín điều lành.', 'Tục ngữ'),
  Quote('Con hơn cha là nhà có phúc.', 'Tục ngữ'),
  Quote('Tháng Chạp là tháng trồng khoai, tháng Giêng trồng đậu, tháng Hai trồng cà.', 'Ca dao'),
];

/// Chọn câu theo ngày, để cùng một ngày luôn ra cùng một câu.
Quote quoteForDate(DateTime date) {
  final dayOfYear =
      DateTime.utc(date.year, date.month, date.day).difference(DateTime.utc(date.year, 1, 1)).inDays;
  return quotes[(dayOfYear + date.year * 7) % quotes.length];
}
