package vn.lichbloc.lich_bloc

import android.content.Context
import android.util.Log
import androidx.work.CoroutineWorker
import androidx.work.ExistingPeriodicWorkPolicy
import androidx.work.ExistingWorkPolicy
import androidx.work.OneTimeWorkRequestBuilder
import androidx.work.PeriodicWorkRequestBuilder
import androidx.work.WorkManager
import androidx.work.WorkerParameters
import androidx.work.workDataOf
import java.util.Calendar
import java.util.concurrent.TimeUnit

/**
 * Đặt tờ lịch hôm nay làm hình nền màn hình khóa nếu hôm nay chưa đặt.
 * Ưu tiên ảnh vẽ sẵn (do app vẽ khi đang mở); không có thì chạy Flutter ngầm để vẽ.
 */
class DailySheetWorker(context: Context, params: WorkerParameters) : CoroutineWorker(context, params) {
    override suspend fun doWork(): Result {
        val ok = applyIfNeeded()
        if (inputData.getBoolean(KEY_MIDNIGHT, false)) {
            // Lần chạy lúc 0h tự hẹn lần 0h kế tiếp (nối đuôi, không hủy chính nó)
            // và không tự thử lại: việc chạy mỗi giờ sẽ bù nếu lần này lỗi.
            DailyScheduler.scheduleNextMidnight(applicationContext, fromWorker = true)
            return Result.success()
        }
        return if (ok) Result.success() else Result.retry()
    }

    private suspend fun applyIfNeeded(): Boolean {
        val ctx = applicationContext
        val prefs = DailyScheduler.prefs(ctx)
        val today = SheetStore.todayKey()
        if (prefs.getString(KEY_LAST_APPLIED, null) == today) return true
        return try {
            val png = SheetStore.readToday(ctx) ?: HeadlessRenderer.renderToday(ctx)
            if (png == null) {
                Log.w(TAG, "Chưa có ảnh tờ lịch cho $today")
                false
            } else {
                LockWallpaper.apply(ctx, png)
                prefs.edit().putString(KEY_LAST_APPLIED, today).apply()
                Log.i(TAG, "Đã đặt tờ lịch $today")
                true
            }
        } catch (e: Exception) {
            Log.e(TAG, "Lỗi đặt tờ lịch", e)
            false
        }
    }

    companion object {
        const val TAG = "LichBloc"
        const val KEY_MIDNIGHT = "midnight"
        const val KEY_LAST_APPLIED = "last_applied"
    }
}

/**
 * Hẹn giờ:
 *  - Một việc chạy ngay sau 0h mỗi đêm (tự hẹn lại sau mỗi lần chạy).
 *  - Một việc lặp mỗi giờ làm lưới an toàn, phòng khi máy ở chế độ ngủ sâu
 *    làm lỡ mốc 0h. Việc này chỉ đặt hình nền khi hôm nay chưa đặt.
 */
object DailyScheduler {
    private const val MIDNIGHT_WORK = "sheet_midnight"
    private const val HOURLY_WORK = "sheet_hourly"
    private const val KEY_ENABLED = "daily_enabled"

    fun prefs(context: Context) = context.getSharedPreferences("lich_bloc", Context.MODE_PRIVATE)

    fun isEnabled(context: Context) = prefs(context).getBoolean(KEY_ENABLED, false)

    fun enable(context: Context) {
        prefs(context).edit()
            .putBoolean(KEY_ENABLED, true)
            .remove(DailySheetWorker.KEY_LAST_APPLIED) // đặt lại ngay hôm nay
            .apply()
        val wm = WorkManager.getInstance(context)
        wm.enqueueUniquePeriodicWork(
            HOURLY_WORK,
            ExistingPeriodicWorkPolicy.UPDATE,
            PeriodicWorkRequestBuilder<DailySheetWorker>(1, TimeUnit.HOURS).build(),
        )
        scheduleNextMidnight(context, fromWorker = false)
    }

    fun disable(context: Context) {
        prefs(context).edit().putBoolean(KEY_ENABLED, false).apply()
        val wm = WorkManager.getInstance(context)
        wm.cancelUniqueWork(MIDNIGHT_WORK)
        wm.cancelUniqueWork(HOURLY_WORK)
    }

    fun scheduleNextMidnight(context: Context, fromWorker: Boolean) {
        if (!isEnabled(context)) return
        val now = Calendar.getInstance()
        val next = (now.clone() as Calendar).apply {
            add(Calendar.DAY_OF_YEAR, 1)
            set(Calendar.HOUR_OF_DAY, 0)
            set(Calendar.MINUTE, 0)
            set(Calendar.SECOND, 30)
            set(Calendar.MILLISECOND, 0)
        }
        val request = OneTimeWorkRequestBuilder<DailySheetWorker>()
            .setInitialDelay(next.timeInMillis - now.timeInMillis, TimeUnit.MILLISECONDS)
            .setInputData(workDataOf(DailySheetWorker.KEY_MIDNIGHT to true))
            .build()
        // Gọi từ trong worker: nối đuôi để không hủy chính worker đang chạy.
        val policy = if (fromWorker) ExistingWorkPolicy.APPEND_OR_REPLACE else ExistingWorkPolicy.REPLACE
        WorkManager.getInstance(context).enqueueUniqueWork(MIDNIGHT_WORK, policy, request)
    }
}
