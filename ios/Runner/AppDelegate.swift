import Flutter
import UIKit
import UserNotifications

@main
@objc class AppDelegate: FlutterAppDelegate {
  override func application(
    _ application: UIApplication,
    didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
  ) -> Bool {
    GeneratedPluginRegistrant.register(with: self)

    // Cho phép hiện thông báo nhắc nhở cả khi app đang mở.
    UNUserNotificationCenter.current().delegate = self as UNUserNotificationCenterDelegate

    // Kênh 'lich_bloc/platform': khớp với lib/platform/platform_bridge.dart.
    // iOS không cho app tự đặt hình nền, nên chỉ có các hàm dưới đây.
    if let registrar = self.registrar(forPlugin: "LichBlocPlatform") {
      let channel = FlutterMethodChannel(name: "lich_bloc/platform", binaryMessenger: registrar.messenger())
      channel.setMethodCallHandler { call, result in
        switch call.method {
        case "getSheetDir":
          result(SheetStore.directory().path)
        case "getScreenSize":
          result(SheetStore.screenSizePx())
        case "manufacturer":
          result("apple")
        default:
          result(FlutterMethodNotImplemented)
        }
      }
    }

    return super.application(application, didFinishLaunchingWithOptions: launchOptions)
  }
}
