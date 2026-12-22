package com.mredazz.reda.adhan

import android.app.AlarmManager
import android.app.NotificationManager
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.media.AudioManager

/**
 * بيصحى وقت الصلاة.
 *
 * لو الموبايل صامت أو على وضع عدم الإزعاج، والمستخدم مش طالب إن الأذان يرن
 * في الحالتين، بنكتفي بإشعار من غير صوت. غير كده بنشغّل الأذان من خدمة
 * في المقدمة، لأن ده الطريق الوحيد المسموح في أندرويد ١٥.
 */
class AdhanReceiver : BroadcastReceiver() {

    override fun onReceive(context: Context, intent: Intent) {
        if (intent.action == AlarmManager.ACTION_SCHEDULE_EXACT_ALARM_PERMISSION_STATE_CHANGED) {
            // المستخدم فعّل إذن المنبهات من الإعدادات: بنعيد تسجيل الأذانات.
            AdhanScheduler.rescheduleFromStored(context)
            return
        }

        val prayer = intent.getStringExtra(AdhanScheduler.EXTRA_PRAYER) ?: return
        val name = intent.getStringExtra(AdhanScheduler.EXTRA_NAME) ?: prayer
        val ringThrough = AdhanScheduler.ringThroughSilent(context)
        val voice = AdhanAssets.normalize(intent.getStringExtra(AdhanScheduler.EXTRA_VOICE))

        val shouldSound = ringThrough || (!isSilent(context) && !isDoNotDisturb(context))
        if (!shouldSound) {
            AdhanNotifier.showQuiet(context, prayer, name)
            return
        }
        AdhanService.play(context, prayer, name, ringThrough, voice)
    }

    private fun isSilent(context: Context): Boolean {
        val audio = context.getSystemService(Context.AUDIO_SERVICE) as? AudioManager
            ?: return false
        return audio.ringerMode != AudioManager.RINGER_MODE_NORMAL
    }

    private fun isDoNotDisturb(context: Context): Boolean {
        val manager = context.getSystemService(Context.NOTIFICATION_SERVICE) as? NotificationManager
            ?: return false
        return manager.currentInterruptionFilter != NotificationManager.INTERRUPTION_FILTER_ALL
    }
}
