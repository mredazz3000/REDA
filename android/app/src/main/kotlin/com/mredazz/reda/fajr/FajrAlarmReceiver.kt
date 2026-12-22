package com.mredazz.reda.fajr

import android.app.AlarmManager
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent

/**
 * بيصحى وقت الفجر: بيظهر المنبه، وبعدها بيسجّل منبه بكرة على نفس الوقت.
 *
 * كده المنبه بيفضل شغال حتى لو التطبيق مقفول، من غير أي خدمة في الخلفية.
 */
class FajrAlarmReceiver : BroadcastReceiver() {

    override fun onReceive(context: Context, intent: Intent) {
        if (intent.action == AlarmManager.ACTION_SCHEDULE_EXACT_ALARM_PERMISSION_STATE_CHANGED) {
            // المستخدم فعّل إذن المنبهات من الإعدادات: بنعيد التسجيل.
            FajrAlarmScheduler.rescheduleIfEnabled(context)
            return
        }
        FajrAlarmNotifier.show(context)
        FajrAlarmScheduler.rescheduleIfEnabled(context)
    }
}
