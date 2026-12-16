package vn.lichbloc.lich_bloc

import android.app.WallpaperManager
import android.content.Context
import android.graphics.BitmapFactory
import android.os.Build
import android.util.DisplayMetrics
import android.view.WindowManager
import java.io.File
import java.util.Calendar

/** Thư mục ảnh tờ lịch vẽ sẵn. Tên file: yyyy-MM-dd.png (khớp sheet_renderer.dart). */
object SheetStore {
    fun dir(context: Context): File = File(context.filesDir, "sheets").apply { mkdirs() }

    fun todayKey(): String {
        val c = Calendar.getInstance()
        return "%04d-%02d-%02d".format(c.get(Calendar.YEAR), c.get(Calendar.MONTH) + 1, c.get(Calendar.DAY_OF_MONTH))
    }

    fun readToday(context: Context): ByteArray? {
        val f = File(dir(context), "${todayKey()}.png")
        return if (f.exists() && f.length() > 0) f.readBytes() else null
    }
}

/** Kích thước màn hình thật (pixel), dùng làm kích thước ảnh hình nền. */
object ScreenInfo {
    fun size(context: Context): Map<String, Int> {
        val wm = context.getSystemService(Context.WINDOW_SERVICE) as WindowManager
        return if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.R) {
            val b = wm.maximumWindowMetrics.bounds
            mapOf("width" to b.width(), "height" to b.height())
        } else {
            val m = DisplayMetrics()
            @Suppress("DEPRECATION")
            wm.defaultDisplay.getRealMetrics(m)
            mapOf("width" to m.widthPixels, "height" to m.heightPixels)
        }
    }
}

/** Đặt ảnh PNG làm hình nền MÀN HÌNH KHÓA (không đụng tới màn hình chính). */
object LockWallpaper {
    fun apply(context: Context, png: ByteArray) {
        val bitmap = BitmapFactory.decodeByteArray(png, 0, png.size)
            ?: throw IllegalArgumentException("Ảnh tờ lịch không hợp lệ")
        try {
            val wm = WallpaperManager.getInstance(context)
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.N) {
                wm.setBitmap(bitmap, null, true, WallpaperManager.FLAG_LOCK)
            } else {
                // Android 6 trở xuống không tách riêng màn hình khóa.
                wm.setBitmap(bitmap)
            }
        } finally {
            bitmap.recycle()
        }
    }
}
