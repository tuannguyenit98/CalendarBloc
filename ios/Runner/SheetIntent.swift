// iOS không cho app tự đổi hình nền. Cách làm: app cung cấp thao tác
// "Tạo tờ lịch hôm nay" cho ứng dụng Phím tắt (Shortcuts). Người dùng tạo một
// Tự động hóa: mỗi ngày 0:01 -> "Tạo tờ lịch hôm nay" -> "Đặt hình nền" (màn hình khóa).

import AppIntents
import Flutter
import UIKit
import UniformTypeIdentifiers

/// Thư mục ảnh tờ lịch vẽ sẵn. Tên file: yyyy-MM-dd.png (khớp sheet_renderer.dart).
enum SheetStore {
  static func directory() -> URL {
    let base = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
    let dir = base.appendingPathComponent("sheets", isDirectory: true)
    try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
    return dir
  }

  static func todayKey() -> String {
    let f = DateFormatter()
    f.calendar = Calendar(identifier: .gregorian)
    f.locale = Locale(identifier: "en_US_POSIX")
    f.timeZone = .current
    f.dateFormat = "yyyy-MM-dd"
    return f.string(from: Date())
  }

  static func readToday() -> Data? {
    try? Data(contentsOf: directory().appendingPathComponent("\(todayKey()).png"))
  }

  /// Kích thước màn hình thật (pixel), luôn theo chiều dọc.
  static func screenSizePx() -> [String: Int] {
    let b = UIScreen.main.nativeBounds
    return ["width": Int(min(b.width, b.height)), "height": Int(max(b.width, b.height))]
  }
}

/// Phương án dự phòng khi chưa có ảnh vẽ sẵn: chạy Flutter ngầm để vẽ tờ lịch
/// hôm nay (hàm backgroundMain() trong main.dart).
@MainActor
enum HeadlessSheetRenderer {
  enum RenderError: Error {
    case failed(String)
    case timeout
  }

  static func renderToday() async throws -> Data {
    let engine = FlutterEngine(name: "lich_bloc_background", project: nil, allowHeadlessExecution: true)
    let channel = FlutterMethodChannel(name: "lich_bloc/background", binaryMessenger: engine.binaryMessenger)
    defer {
      channel.setMethodCallHandler(nil)
      engine.destroyContext()
    }
    return try await withCheckedThrowingContinuation { cont in
      var finished = false
      func finish(_ r: Result<Data, Error>) {
        if finished { return }
        finished = true
        cont.resume(with: r)
      }
      channel.setMethodCallHandler { call, result in
        switch call.method {
        case "getScreenSize":
          result(SheetStore.screenSizePx())
        case "sheetReady":
          result(nil)
          if let d = call.arguments as? FlutterStandardTypedData {
            finish(.success(d.data))
          } else {
            finish(.failure(RenderError.failed("Không nhận được ảnh")))
          }
        case "sheetFailed":
          result(nil)
          finish(.failure(RenderError.failed(call.arguments as? String ?? "")))
        default:
          result(FlutterMethodNotImplemented)
        }
      }
      engine.run(withEntrypoint: "backgroundMain")
      // Đăng ký plugin (path_provider) để Dart đọc được dữ liệu nhắc nhở.
      GeneratedPluginRegistrant.register(with: engine)
      DispatchQueue.main.asyncAfter(deadline: .now() + 30) { finish(.failure(RenderError.timeout)) }
    }
  }
}

@available(iOS 16.0, *)
struct CreateTodaySheetIntent: AppIntent {
  static let title: LocalizedStringResource = "Tạo tờ lịch hôm nay"
  static let description = IntentDescription(
    "Tạo ảnh tờ lịch bloc của hôm nay. Dùng cùng tác vụ \"Đặt hình nền\" để đặt lên màn hình khóa.")
  static let openAppWhenRun = false

  @MainActor
  func perform() async throws -> some IntentResult & ReturnsValue<IntentFile> {
    let png: Data
    if let cached = SheetStore.readToday() {
      png = cached
    } else {
      png = try await HeadlessSheetRenderer.renderToday()
    }
    let file = IntentFile(data: png, filename: "to-lich-\(SheetStore.todayKey()).png", type: .png)
    return .result(value: file)
  }
}

@available(iOS 16.0, *)
struct LichBlocShortcuts: AppShortcutsProvider {
  static var appShortcuts: [AppShortcut] {
    AppShortcut(
      intent: CreateTodaySheetIntent(),
      phrases: ["Tạo tờ lịch hôm nay bằng \(.applicationName)"]
    )
  }
}
