package vn.lichbloc.lich_bloc

import android.os.Build
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "lich_bloc/platform")
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "getSheetDir" -> result.success(SheetStore.dir(this).absolutePath)
                    "getScreenSize" -> result.success(ScreenInfo.size(this))
                    "setLockWallpaper" -> {
                        val png = call.arguments as? ByteArray
                        if (png == null) {
                            result.error("bad_args", "Thiếu ảnh PNG", null)
                        } else {
                            // Đặt hình nền tốn vài trăm ms: làm ở luồng phụ.
                            Thread {
                                try {
                                    LockWallpaper.apply(applicationContext, png)
                                    DailyScheduler.prefs(this).edit()
                                        .putString(DailySheetWorker.KEY_LAST_APPLIED, SheetStore.todayKey())
                                        .apply()
                                    runOnUiThread { result.success(true) }
                                } catch (e: Exception) {
                                    runOnUiThread { result.error("wallpaper_failed", e.message, null) }
                                }
                            }.start()
                        }
                    }
                    "enableDaily" -> {
                        DailyScheduler.enable(this)
                        result.success(true)
                    }
                    "disableDaily" -> {
                        DailyScheduler.disable(this)
                        result.success(true)
                    }
                    "isDailyEnabled" -> result.success(DailyScheduler.isEnabled(this))
                    "manufacturer" -> result.success(Build.MANUFACTURER ?: "")
                    else -> result.notImplemented()
                }
            }
    }
}
