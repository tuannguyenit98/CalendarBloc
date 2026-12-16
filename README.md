# Lịch Bloc (bản MVP)

App lịch âm dương cho gia đình: **tờ lịch bloc trên màn hình khóa tự đổi mỗi ngày lúc 0h**, nhắc nhở có âm thanh
(lặp theo âm lịch), ghi chú theo ngày, hồ sơ cả nhà (ông bà, bố mẹ, con) kèm lịch tiêm chủng cho con.

## Tính năng

| Tab | Có gì |
| --- | --- |
| Hôm nay | Tờ lịch bloc; vuốt lên để xé sang ngày sau, vuốt xuống về hôm trước, chạm để lật mặt sau (việc + ghi chú) |
| Lịch tháng | Ngày dương và âm, chấm màu ngày có việc, việc 14 ngày tới, thêm nhanh nhắc Mùng 1 và Rằm |
| Gia đình | Ông bà, bố mẹ, các con, người thân (màu riêng, việc của từng người, ngày sinh kèm âm lịch); với con: lịch tiêm chủng mở rộng tự tạo từ ngày sinh, đánh dấu đã tiêm |
| Hình nền | Xem trước màn hình khóa, in nhắc nhở lên tờ lịch, chữ Hán, ca dao, vị trí, màu nền hoặc ảnh nền của bạn (tờ lịch ghép lên ảnh, giữ nguyên hình nền), tự đổi lúc 0h |

- Sự kiện lặp: không lặp, hằng ngày, hằng tuần, hằng tháng/năm theo dương hoặc âm lịch (xử lý tháng nhuận, tháng thiếu).
- Nhắc trước: đúng giờ, 15 phút, 1 giờ, 1 ngày, 3 ngày. Âm báo: chuông gió, chuông chùa, mõ gỗ (tự tổng hợp
  bằng `tool/make_sounds.py`), hoặc âm mặc định.
- Mức báo thức (Android): kêu liên tục, hiện toàn màn hình cả khi khóa máy.
- Trang ngày: ghi chú, danh sách việc cần làm, mẫu soạn sẵn (Rằm, Tết, đám giỗ, đi tiêm).
- Dữ liệu lưu trên máy (`lich_bloc.json` trong Application Support), không gửi đi đâu.

Tài liệu tính năng: https://claude.ai/artifact/P13drV399me6JDnUgcKxk5

## Cấu trúc

```
lib/
  main.dart                    Khởi động: tải dữ liệu, 4 tab; backgroundMain() cho native gọi ngầm
  background.dart              Vẽ tờ lịch khi native chạy Flutter ngầm
  lunar/lunar_calendar.dart    Âm lịch Việt Nam (Hồ Ngọc Đức, UTC+7), tháng nhuận, âm -> dương
  lunar/can_chi.dart           Can chi, giờ hoàng đạo, tiết khí
  sheet/sheet_data.dart        Mọi chữ in trên tờ lịch của một ngày, ngày lễ
  sheet/sheet_painter.dart     Vẽ tờ lịch bằng Canvas (dùng chung cho xem trước và xuất ảnh)
  sheet/sheet_renderer.dart    Xuất PNG, vẽ sẵn ảnh 14 ngày tới vào thư mục sheets/
  sheet/quotes.dart            Ca dao, tục ngữ
  data/models.dart             Sự kiện, ghi chú, người trong gia đình
  data/recurrence.dart         Ngày xảy ra của sự kiện lặp (dương/âm, tháng nhuận)
  data/vaccine_schedule.dart   Lịch tiêm chủng mở rộng (tham khảo)
  data/app_store.dart          Kho dữ liệu, lưu JSON
  notifications/reminder_scheduler.dart  Hẹn thông báo có âm thanh (30 ngày tới, tối đa 60)
  ui/                          Các màn hình
  platform/platform_bridge.dart  Kênh gọi sang Kotlin/Swift
android/app/src/main/kotlin/vn/lichbloc/lich_bloc/
  MainActivity.kt              Kênh lich_bloc/platform
  SheetStore.kt                Đọc ảnh vẽ sẵn, kích thước màn hình, đặt hình nền màn hình khóa
  DailySheetWorker.kt          WorkManager: chạy sau 0h mỗi đêm + mỗi giờ làm lưới an toàn
  HeadlessRenderer.kt          Dự phòng: chạy Flutter ngầm để vẽ khi chưa có ảnh vẽ sẵn
ios/Runner/
  SheetIntent.swift            App Intent "Tạo tờ lịch hôm nay" cho ứng dụng Phím tắt
  AppDelegate.swift            Kênh lich_bloc/platform
```

## Cách hoạt động

1. Mỗi lần mở app, Flutter vẽ sẵn ảnh tờ lịch cho 14 ngày tới (`sheets/yyyy-MM-dd.png`).
2. **Android:** WorkManager chạy ngay sau 0h, lấy ảnh hôm nay và đặt làm hình nền màn hình khóa
   (`WallpaperManager.FLAG_LOCK`). Thêm một việc chạy mỗi giờ để bù nếu máy ngủ sâu làm lỡ mốc 0h.
3. **iOS:** người dùng tạo Tự động hóa trong Phím tắt: 0:01 hằng ngày -> "Tạo tờ lịch hôm nay"
   -> "Đặt hình nền" (màn hình khóa). App Intent trả về ảnh vẽ sẵn của hôm nay.
4. Nếu hết ảnh vẽ sẵn (lâu không mở app), native khởi động Flutter ngầm, gọi `backgroundMain()` để vẽ.

## Chạy

```
flutter pub get
flutter test          # test âm lịch + vẽ thử ảnh ra build/preview/
flutter run           # cần máy Android thật hoặc giả lập
```

iOS cần máy Mac có Xcode: `flutter build ios` hoặc mở `ios/Runner.xcworkspace`.

## Font

Tải Anton và Oswald (Google Fonts, giấy phép OFL) vào `assets/fonts/`, rồi bỏ dấu `#` ở phần
`fonts:` trong `pubspec.yaml`. Chưa có font thì tờ lịch dùng font hệ thống.

## Cần thử trên máy thật

- Xiaomi, Oppo, Vivo, Samsung: tờ lịch có tự đổi sau 0h không khi máy để qua đêm.
- Hình nền động của hãng (Xiaomi Carousel, Samsung Dynamic Lock Screen) có ghi đè không.
- Vẽ ngầm bằng Flutter (phương án dự phòng) trên Android và trong App Intent của iOS.
- iOS: tác vụ "Tạo tờ lịch hôm nay" có hiện trong Phím tắt và chạy được khi máy đang khóa.
- Nhắc nhở: có kêu đúng giờ khi máy khóa qua đêm; mức báo thức có hiện toàn màn hình không.
- iOS: âm báo tùy chỉnh, thông báo khi app đang mở.

## Giới hạn hiện tại

- Nhắc nhở chỉ được hẹn trước 30 ngày (iOS giữ tối đa 64 thông báo). Mỗi lần mở app sẽ hẹn tiếp,
  nên cần mở app ít nhất mỗi tháng một lần.
- iOS chưa có mức báo thức thật (cần AlarmKit, iOS 26+).
- Lịch tiêm là lịch tham khảo, cần đối chiếu với trạm y tế.

## Chưa làm (bản 2, bản 3)

Đồng bộ và chia sẻ lịch gia đình, phân công đón con, lịch học, tăng trưởng, nhập bằng giọng nói, nhật ký ảnh.
