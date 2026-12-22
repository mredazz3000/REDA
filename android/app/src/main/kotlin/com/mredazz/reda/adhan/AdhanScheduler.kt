package com.mredazz.reda.adhan

import android.app.AlarmManager
import android.app.PendingIntent
import android.content.Context
import android.content.Intent
import android.net.Uri
import android.os.Build
import org.json.JSONArray
import org.json.JSONObject

/**
 * تسجيل أذان الصلوات في نظام أندرويد.
 *
 * التطبيق بيحسب المواقيت على الموبايل وبيبعتها هنا مرة واحدة (سبعة أيام
 * قدام)، فالنظام بيضرب الأذان من غير ما يحتاج نت ولا يحتاج التطبيق يفتح.
 *
 * بنستخدم setAlarmClock زي منبه الفجر: أدق حاجة في النظام، مش بتتأجل في
 * وضع Doze، والنظام بيعتبرها منبه حقيقي مش تنبيه عادي.
 */
object AdhanScheduler {

    const val PREFS = "reda_adhan"
    const val ACTION_FIRE = "com.mredazz.reda.adhan.FIRE"
    const val EXTRA_PRAYER = "prayer"
    const val EXTRA_NAME = "name"
    const val EXTRA_AT = "at"
    const val EXTRA_VOICE = "voice"

    private const val KEY_ENABLED = "enabled"
    private const val KEY_RING_THROUGH_SILENT = "ringThroughSilent"
    private const val KEY_SLOTS = "slots"

    // كل أذان له رقم طلب ثابت، عشان نقدر نلاقيه ونقفله بعدين.
    private const val REQUEST_BASE = 8100
    private const val MAX_SLOTS = 80

    fun prefs(context: Context) =
        context.getSharedPreferences(PREFS, Context.MODE_PRIVATE)

    fun isEnabled(context: Context): Boolean =
        prefs(context).getBoolean(KEY_ENABLED, false)

    fun ringThroughSilent(context: Context): Boolean =
        prefs(context).getBoolean(KEY_RING_THROUGH_SILENT, false)

    fun canScheduleExact(context: Context): Boolean {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.S) return true
        val manager = context.getSystemService(Context.ALARM_SERVICE) as? AlarmManager
            ?: return false
        return manager.canScheduleExactAlarms()
    }

    /**
     * بيسجّل كل الأذانات الجاية. بيرمي SecurityException لو إذن «المنبهات
     * والتنبيهات» مش مفعّل، عشان الشاشة تقول الحقيقة بدل وعد مش حقيقي.
     */
    fun schedule(context: Context, slots: List<Map<String, Any>>, ringThroughSilent: Boolean) {
        val manager = context.getSystemService(Context.ALARM_SERVICE) as? AlarmManager
            ?: throw IllegalStateException("مفيش مدير منبهات على الجهاز.")
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S && !manager.canScheduleExactAlarms()) {
            throw SecurityException("exact_alarm_denied")
        }

        val now = System.currentTimeMillis()
        cancelAlarms(context)

        val stored = JSONArray()
        var index = 0
        for (slot in slots) {
            if (index >= MAX_SLOTS) break
            val at = (slot["at"] as? Number)?.toLong() ?: continue
            if (at <= now) continue
            val prayer = slot["prayer"] as? String ?: continue
            val name = slot["name"] as? String ?: prayer
            val voice = AdhanAssets.normalize(slot["voice"] as? String)
            manager.setAlarmClock(
                AlarmManager.AlarmClockInfo(at, showIntent(context)),
                fireIntent(context, index, prayer, name, at, voice),
            )
            stored.put(
                JSONObject()
                    .put("prayer", prayer)
                    .put("name", name)
                    .put("at", at)
                    .put("voice", voice),
            )
            index++
        }

        prefs(context).edit()
            .putBoolean(KEY_ENABLED, true)
            .putBoolean(KEY_RING_THROUGH_SILENT, ringThroughSilent)
            .putString(KEY_SLOTS, stored.toString())
            .apply()
    }

    fun cancel(context: Context) {
        cancelAlarms(context)
        prefs(context).edit()
            .putBoolean(KEY_ENABLED, false)
            .remove(KEY_SLOTS)
            .apply()
    }

    /** بيتنادى بعد إعادة التشغيل أو تغيير الوقت: بيعيد تسجيل اللي لسه جاي. */
    fun rescheduleFromStored(context: Context) {
        if (!isEnabled(context)) return
        val slots = storedSlots(context)
        if (slots.isEmpty()) return
        try {
            schedule(context, slots, ringThroughSilent(context))
        } catch (error: Exception) {
            // الإذن مش موجود أو النظام رفض: الحالة هتظهر في الشاشة لما تتفتح.
        }
    }

    fun storedSlots(context: Context): List<Map<String, Any>> {
        val raw = prefs(context).getString(KEY_SLOTS, null) ?: return emptyList()
        return try {
            val array = JSONArray(raw)
            val slots = mutableListOf<Map<String, Any>>()
            for (i in 0 until array.length()) {
                val item = array.optJSONObject(i) ?: continue
                val prayer = item.optString("prayer", "")
                if (prayer.isEmpty()) continue
                slots.add(
                    mapOf(
                        "prayer" to prayer,
                        "name" to item.optString("name", prayer),
                        "at" to item.optLong("at", 0L),
                        "voice" to item.optString("voice", AdhanAssets.DEFAULT),
                    ),
                )
            }
            slots
        } catch (error: Exception) {
            emptyList()
        }
    }

    /** أقرب أذان لسه جاي، من اللي متسجّل فعلاً. */
    fun nextSlot(context: Context): Map<String, Any>? {
        val now = System.currentTimeMillis()
        return storedSlots(context)
            .filter { ((it["at"] as? Long) ?: 0L) > now }
            .minByOrNull { (it["at"] as? Long) ?: Long.MAX_VALUE }
    }

    /** كام أذان متسجّل فعلاً في النظام دلوقتي (مش مجرد نية في التطبيق). */
    fun scheduledCount(context: Context): Int {
        var count = 0
        for (index in 0 until MAX_SLOTS) {
            if (existing(context, index) != null) count++
        }
        return count
    }

    private fun cancelAlarms(context: Context) {
        val manager = context.getSystemService(Context.ALARM_SERVICE) as? AlarmManager ?: return
        for (index in 0 until MAX_SLOTS) {
            val pending = existing(context, index) ?: continue
            manager.cancel(pending)
            pending.cancel()
        }
    }

    private fun existing(context: Context, index: Int): PendingIntent? = PendingIntent.getBroadcast(
        context,
        REQUEST_BASE + index,
        Intent(context, AdhanReceiver::class.java)
            .setAction(ACTION_FIRE)
            .setData(Uri.parse("reda://adhan/$index")),
        PendingIntent.FLAG_NO_CREATE or PendingIntent.FLAG_IMMUTABLE,
    )

    private fun fireIntent(
        context: Context,
        index: Int,
        prayer: String,
        name: String,
        at: Long,
        voice: String,
    ): PendingIntent = PendingIntent.getBroadcast(
        context,
        REQUEST_BASE + index,
        Intent(context, AdhanReceiver::class.java)
            .setAction(ACTION_FIRE)
            .setData(Uri.parse("reda://adhan/$index"))
            .putExtra(EXTRA_PRAYER, prayer)
            .putExtra(EXTRA_NAME, name)
            .putExtra(EXTRA_AT, at)
            .putExtra(EXTRA_VOICE, voice),
        PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
    )

    private fun showIntent(context: Context): PendingIntent = PendingIntent.getActivity(
        context,
        REQUEST_BASE + MAX_SLOTS,
        Intent(context, com.mredazz.reda.MainActivity::class.java),
        PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
    )
}
