package com.mredazz.reda.fajr

import android.app.AlarmManager
import android.app.PendingIntent
import android.content.Context
import android.content.Intent
import android.os.Build
import com.mredazz.reda.MainActivity
import java.util.Calendar

/**
 * تسجيل منبه الفجر في نظام أندرويد.
 *
 * بنستخدم setAlarmClock لأنه أدق حاجة في النظام: مش بيتأجل في وضع Doze،
 * وبيدي المستخدم أيقونة منبه في شريط الحالة، وبيتعامل معاه النظام كمنبه
 * حقيقي مش كتنبيه عادي.
 */
object FajrAlarmScheduler {

    const val PREFS = "reda_fajr"
    const val ACTION_FIRE = "com.mredazz.reda.fajr.FIRE"
    private const val KEY_ENABLED = "enabled"
    private const val KEY_HOUR = "hour"
    private const val KEY_MINUTE = "minute"
    private const val KEY_NEXT = "nextTriggerAt"
    private const val REQUEST_FIRE = 7301
    private const val REQUEST_SHOW = 7302

    fun prefs(context: Context) = context.getSharedPreferences(PREFS, Context.MODE_PRIVATE)

    fun isEnabled(context: Context): Boolean = prefs(context).getBoolean(KEY_ENABLED, false)

    fun savedHour(context: Context): Int = prefs(context).getInt(KEY_HOUR, -1)

    fun savedMinute(context: Context): Int = prefs(context).getInt(KEY_MINUTE, -1)

    fun nextTriggerAt(context: Context): Long = prefs(context).getLong(KEY_NEXT, 0L)

    /** أول مرة هيضرب فيها المنبه: النهاردة لو الوقت لسه جاي، وإلا بكرة. */
    fun nextTrigger(hour: Int, minute: Int, now: Long = System.currentTimeMillis()): Long {
        val calendar = Calendar.getInstance()
        calendar.timeInMillis = now
        calendar.set(Calendar.HOUR_OF_DAY, hour)
        calendar.set(Calendar.MINUTE, minute)
        calendar.set(Calendar.SECOND, 0)
        calendar.set(Calendar.MILLISECOND, 0)
        if (calendar.timeInMillis <= now) {
            calendar.add(Calendar.DAY_OF_YEAR, 1)
        }
        return calendar.timeInMillis
    }

    fun canScheduleExact(context: Context): Boolean {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.S) return true
        val manager = context.getSystemService(Context.ALARM_SERVICE) as? AlarmManager ?: return false
        return manager.canScheduleExactAlarms()
    }

    /**
     * بيسجّل المنبه. بيرمي SecurityException لو إذن «المنبهات والتنبيهات» مش
     * مفعّل، عشان الشاشة تقول الحقيقة بدل ما تدّعي إن المنبه متضبط.
     */
    fun schedule(context: Context, hour: Int, minute: Int) {
        val manager = context.getSystemService(Context.ALARM_SERVICE) as? AlarmManager
            ?: throw IllegalStateException("مفيش مدير منبهات على الجهاز.")
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S && !manager.canScheduleExactAlarms()) {
            throw SecurityException("exact_alarm_denied")
        }
        val triggerAt = nextTrigger(hour, minute)
        manager.setAlarmClock(
            AlarmManager.AlarmClockInfo(triggerAt, showIntent(context)),
            fireIntent(context),
        )
        prefs(context).edit()
            .putBoolean(KEY_ENABLED, true)
            .putInt(KEY_HOUR, hour)
            .putInt(KEY_MINUTE, minute)
            .putLong(KEY_NEXT, triggerAt)
            .apply()
    }

    fun cancel(context: Context) {
        val manager = context.getSystemService(Context.ALARM_SERVICE) as? AlarmManager
        manager?.cancel(fireIntent(context))
        prefs(context).edit()
            .putBoolean(KEY_ENABLED, false)
            .remove(KEY_NEXT)
            .apply()
    }

    /** هل فيه منبه مسجّل فعلاً في النظام دلوقتي؟ (مش مجرد نية في التطبيق) */
    fun isScheduled(context: Context): Boolean {
        val flags = PendingIntent.FLAG_NO_CREATE or PendingIntent.FLAG_IMMUTABLE
        val intent = Intent(context, FajrAlarmReceiver::class.java).setAction(ACTION_FIRE)
        return PendingIntent.getBroadcast(context, REQUEST_FIRE, intent, flags) != null
    }

    /** بيتنادى بعد إعادة التشغيل أو تغيير الوقت: بيعيد تسجيل المنبه لو مفعّل. */
    fun rescheduleIfEnabled(context: Context) {
        if (!isEnabled(context)) return
        val hour = savedHour(context)
        val minute = savedMinute(context)
        if (hour < 0 || minute < 0) return
        try {
            schedule(context, hour, minute)
        } catch (error: Exception) {
            // الإذن مش موجود أو النظام رفض: الحالة هتظهر في الشاشة لما تتفتح.
        }
    }

    private fun fireIntent(context: Context): PendingIntent = PendingIntent.getBroadcast(
        context,
        REQUEST_FIRE,
        Intent(context, FajrAlarmReceiver::class.java).setAction(ACTION_FIRE),
        PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
    )

    private fun showIntent(context: Context): PendingIntent = PendingIntent.getActivity(
        context,
        REQUEST_SHOW,
        Intent(context, MainActivity::class.java),
        PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
    )
}
