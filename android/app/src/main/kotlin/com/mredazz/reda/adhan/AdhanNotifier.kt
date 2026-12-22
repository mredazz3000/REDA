package com.mredazz.reda.adhan

import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.content.Context
import android.content.Intent
import android.os.Build
import androidx.core.app.NotificationCompat
import com.mredazz.reda.MainActivity
import com.mredazz.reda.R

/**
 * إشعارات الأذان.
 *
 * قناتين بس: واحدة للصوت اللي شغال (من غير أي صوت من الإشعار نفسه، لأن
 * الصوت جاي من مشغّل الميديا)، وواحدة للأذان اللي مش بيرن (الموبايل صامت
 * والمستخدم مش طالب إنه يرن).
 */
object AdhanNotifier {

    private const val CHANNEL_PLAYING = "adhan_playing"
    private const val CHANNEL_QUIET = "adhan_quiet"
    const val NOTIFICATION_PLAYING = 7501
    private const val NOTIFICATION_QUIET = 7502
    private const val NOTIFICATION_NOTICE = 7503

    fun ensureChannels(context: Context) {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.O) return
        val manager = context.getSystemService(Context.NOTIFICATION_SERVICE) as? NotificationManager
            ?: return
        if (manager.getNotificationChannel(CHANNEL_PLAYING) == null) {
            manager.createNotificationChannel(
                NotificationChannel(
                    CHANNEL_PLAYING,
                    "الأذان شغال",
                    NotificationManager.IMPORTANCE_LOW,
                ).apply {
                    description = "إشعار فيه زرار إيقاف الأذان وقت الصلاة"
                    setSound(null, null)
                    enableVibration(false)
                    lockscreenVisibility = android.app.Notification.VISIBILITY_PUBLIC
                },
            )
        }
        if (manager.getNotificationChannel(CHANNEL_QUIET) == null) {
            manager.createNotificationChannel(
                NotificationChannel(
                    CHANNEL_QUIET,
                    "وقت الصلاة (بدون صوت)",
                    NotificationManager.IMPORTANCE_HIGH,
                ).apply {
                    description = "بيظهر لما الموبايل صامت والأذان مش المفروض يرن"
                    setSound(null, null)
                    enableVibration(false)
                    lockscreenVisibility = android.app.Notification.VISIBILITY_PUBLIC
                },
            )
        }
    }

    /** الإشعار اللي بيشتغل مع الصوت، وفيه زرار إيقاف واحد. */
    fun playing(context: Context, name: String): android.app.Notification {
        ensureChannels(context)
        return NotificationCompat.Builder(context, CHANNEL_PLAYING)
            .setSmallIcon(R.drawable.ic_fajr_alarm)
            .setContentTitle("أذان $name")
            .setContentText("اضغط «إيقاف الأذان» لو عايز تسكته")
            .setPriority(NotificationCompat.PRIORITY_LOW)
            .setCategory(NotificationCompat.CATEGORY_TRANSPORT)
            .setVisibility(NotificationCompat.VISIBILITY_PUBLIC)
            .setOngoing(true)
            .setOnlyAlertOnce(true)
            .setSilent(true)
            .setContentIntent(openApp(context))
            .addAction(
                R.drawable.ic_fajr_alarm,
                "إيقاف الأذان",
                stopIntent(context),
            )
            .build()
    }

    /** إشعار بدون صوت: الموبايل صامت أو على وضع عدم الإزعاج. */
    fun showQuiet(context: Context, prayer: String, name: String) {
        ensureChannels(context)
        if (!canNotify(context)) return
        val manager = context.getSystemService(Context.NOTIFICATION_SERVICE) as? NotificationManager
            ?: return
        val notification = NotificationCompat.Builder(context, CHANNEL_QUIET)
            .setSmallIcon(R.drawable.ic_fajr_alarm)
            .setContentTitle("حان وقت $name")
            .setContentText("الأذان مش بيرن: الموبايل صامت أو على وضع عدم الإزعاج.")
            .setPriority(NotificationCompat.PRIORITY_HIGH)
            .setCategory(NotificationCompat.CATEGORY_ALARM)
            .setVisibility(NotificationCompat.VISIBILITY_PUBLIC)
            .setAutoCancel(true)
            .setSilent(true)
            .setContentIntent(openApp(context))
            .build()
        manager.notify(NOTIFICATION_QUIET, notification)
    }

    /** إشعار بدون صوت بنص من عندنا: الأذان مشتغلش، أو الصوت اتغيّر. */
    fun showNotice(context: Context, name: String, text: String) {
        ensureChannels(context)
        if (!canNotify(context)) return
        val manager = context.getSystemService(Context.NOTIFICATION_SERVICE) as? NotificationManager
            ?: return
        val notification = NotificationCompat.Builder(context, CHANNEL_QUIET)
            .setSmallIcon(R.drawable.ic_fajr_alarm)
            .setContentTitle("حان وقت $name")
            .setContentText(text)
            .setStyle(NotificationCompat.BigTextStyle().bigText(text))
            .setPriority(NotificationCompat.PRIORITY_HIGH)
            .setCategory(NotificationCompat.CATEGORY_ALARM)
            .setVisibility(NotificationCompat.VISIBILITY_PUBLIC)
            .setAutoCancel(true)
            .setSilent(true)
            .setContentIntent(openApp(context))
            .build()
        manager.notify(NOTIFICATION_NOTICE, notification)
    }

    fun cancel(context: Context) {
        val manager = context.getSystemService(Context.NOTIFICATION_SERVICE) as? NotificationManager
            ?: return
        manager.cancel(NOTIFICATION_PLAYING)
    }

    fun cancelQuiet(context: Context) {
        val manager = context.getSystemService(Context.NOTIFICATION_SERVICE) as? NotificationManager
            ?: return
        manager.cancel(NOTIFICATION_QUIET)
    }

    private fun canNotify(context: Context): Boolean {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.TIRAMISU) {
            val manager = context.getSystemService(Context.NOTIFICATION_SERVICE) as? NotificationManager
            return manager?.areNotificationsEnabled() ?: true
        }
        return androidx.core.content.ContextCompat.checkSelfPermission(
            context,
            android.Manifest.permission.POST_NOTIFICATIONS,
        ) == android.content.pm.PackageManager.PERMISSION_GRANTED
    }

    private fun stopIntent(context: Context): PendingIntent = PendingIntent.getService(
        context,
        9101,
        Intent(context, AdhanService::class.java).setAction(AdhanService.ACTION_STOP),
        PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
    )

    private fun openApp(context: Context): PendingIntent = PendingIntent.getActivity(
        context,
        9102,
        Intent(context, MainActivity::class.java)
            .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_CLEAR_TOP),
        PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
    )
}
