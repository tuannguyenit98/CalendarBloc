package vn.lichbloc.lich_bloc

import android.content.Context
import io.flutter.FlutterInjector
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.embedding.engine.dart.DartExecutor
import io.flutter.plugin.common.MethodChannel
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.suspendCancellableCoroutine
import kotlinx.coroutines.withContext
import kotlinx.coroutines.withTimeoutOrNull
import kotlin.coroutines.resume

/**
 * Phương án dự phòng: khởi động Flutter chạy ngầm (không giao diện) để vẽ tờ lịch
 * hôm nay, khi chưa có ảnh vẽ sẵn. Dart chạy hàm backgroundMain() trong main.dart.
 */
object HeadlessRenderer {
    private const val CHANNEL = "lich_bloc/background"
    private const val TIMEOUT_MS = 30_000L

    suspend fun renderToday(context: Context): ByteArray? = withContext(Dispatchers.Main) {
        val app = context.applicationContext
        val loader = FlutterInjector.instance().flutterLoader()
        loader.startInitialization(app)
        loader.ensureInitializationComplete(app, null)
        val engine = FlutterEngine(app)
        try {
            withTimeoutOrNull(TIMEOUT_MS) {
                suspendCancellableCoroutine<ByteArray?> { cont ->
                    MethodChannel(engine.dartExecutor.binaryMessenger, CHANNEL).setMethodCallHandler { call, result ->
                        when (call.method) {
                            "getScreenSize" -> result.success(ScreenInfo.size(app))
                            "sheetReady" -> {
                                result.success(null)
                                if (cont.isActive) cont.resume(call.arguments as? ByteArray)
                            }
                            "sheetFailed" -> {
                                result.success(null)
                                if (cont.isActive) cont.resume(null)
                            }
                            else -> result.notImplemented()
                        }
                    }
                    engine.dartExecutor.executeDartEntrypoint(
                        DartExecutor.DartEntrypoint(loader.findAppBundlePath(), "backgroundMain"),
                    )
                }
            }
        } finally {
            engine.destroy()
        }
    }
}
