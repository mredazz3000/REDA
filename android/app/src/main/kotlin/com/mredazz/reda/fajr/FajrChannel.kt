package com.mredazz.reda.fajr

import android.Manifest
import android.app.Activity
import android.app.NotificationManager
import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import android.net.Uri
import android.os.Build
import android.os.PowerManager
import android.provider.Settings
import androidx.core.app.ActivityCompat
import androidx.core.content.ContextCompat
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel

/**
 * القناة اللي شاشة منبه الفجر بتكلّم بيها أندرويد: الأذون، الضبط، والإلغاء.
 * كل رد بيرجّع حالة حقيقية من النظام، مش من تخمين التطبيق.
 */
class FajrChannel(private val activity: Activity) : MethodChannel.MethodCallHandler {

    companion object {
        private const val CHANNEL = "reda/fajr"
        private const val REQUEST_NOTIFICATIONS = 4201
    }

    private var pendingNotifications: MethodChannel.Result? = null

    fun attach(messenger: BinaryMessenger) {
        MethodChannel(messenger, CHANNEL).setMethodCallHandler(this)
    }

    fun onRequestPermissionsResult(requestCode: Int) {
        if (requestCode != REQUEST_NOTIFICATIONS) return
        val pending = pendingNotifications ?: return
        pendingNotifications = null
        pending.success(notificationsGranted())
    }

    override fun onMethodCall(call: MethodCall, result: MethodChannel.Result) {
        when (call.method) {
            "status" -> result.success(statusMap())
            "schedule" -> schedule(call, result)
            "cancel" -> {
                FajrAlarmScheduler.cancel(activity)
                result.success(statusMap())
            }
            "requestNotifications" -> requestNotifications(result)
            "openExactAlarmSettings" -> {
                openExactAlarmSettings()
                result.success(null)
            }
            "openNotificationSettings" -> {
                openNotificationSettings()
                result.success(null)
            }
            "openBatterySettings" -> {
                openBatterySettings()
                result.success(null)
            }
            else -> result.notImplemented()
        }
    }

    private fun schedule(call: MethodCall, result: MethodChannel.Result) {
        val hour = call.argument<Int>("hour") ?: -1
        val minute = call.argument<Int>("minute") ?: -1
        if (hour !in 0..23 || minute !in 0..59) {
            result.error("bad_time", "وقت المنبه غير صالح.", null)
            return
        }
        if (!FajrAlarmScheduler.canScheduleExact(activity)) {
            result.error(
                "exact_alarm_denied",
                "إذن «المنبهات والتنبيهات» مش مفعّل، فالنظام هيرفض المنبه الدقيق. "
                    + "افتحه من إعدادات أندرويد.",
                null,
            )
            return
        }
        try {
            FajrAlarmScheduler.schedule(activity, hour, minute)
        } catch (error: SecurityException) {
            result.error(
                "exact_alarm_denied",
                "النظام رفض المنبه الدقيق لأن إذن «المنبهات والتنبيهات» مش مفعّل.",
                null,
            )
            return
        } catch (error: Exception) {
            result.error("unknown", "حصل خطأ وإحنا بنسجّل المنبه: ${error.message}", null)
            return
        }
        result.success(statusMap())
    }

    private fun notificationsGranted(): Boolean {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.TIRAMISU) {
            val manager = activity.getSystemService(Context.NOTIFICATION_SERVICE) as? NotificationManager
            return manager?.areNotificationsEnabled() ?: true
        }
        return ContextCompat.checkSelfPermission(
            activity,
            Manifest.permission.POST_NOTIFICATIONS,
        ) == PackageManager.PERMISSION_GRANTED
    }

    private fun requestNotifications(result: MethodChannel.Result) {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.TIRAMISU || notificationsGranted()) {
            result.success(notificationsGranted())
            return
        }
        if (pendingNotifications != null) {
            result.error("busy", "في طلب إشعارات شغال بالفعل.", null)
            return
        }
        pendingNotifications = result
        ActivityCompat.requestPermissions(
            activity,
            arrayOf(Manifest.permission.POST_NOTIFICATIONS),
            REQUEST_NOTIFICATIONS,
        )
    }

    private fun statusMap(): Map<String, Any?> {
        val prefs = FajrAlarmScheduler.prefs(activity)
        val enabled = FajrAlarmScheduler.isEnabled(activity)
        val hour = prefs.getInt("hour", -1)
        val minute = prefs.getInt("minute", -1)
        val next = FajrAlarmScheduler.nextTriggerAt(activity)
        return mapOf(
            "notificationsGranted" to notificationsGranted(),
            "exactAlarmAllowed" to FajrAlarmScheduler.canScheduleExact(activity),
            "exactAlarmSupported" to (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S),
            "fullScreenAllowed" to fullScreenAllowed(),
            "batteryUnrestricted" to batteryUnrestricted(),
            "enabled" to enabled,
            "scheduled" to FajrAlarmScheduler.isScheduled(activity),
            "hour" to if (hour >= 0) hour else null,
            "minute" to if (minute >= 0) minute else null,
            "nextTriggerAt" to if (next > 0) next else null,
        )
    }

    private fun fullScreenAllowed(): Boolean {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.UPSIDE_DOWN_CAKE) return true
        val manager = activity.getSystemService(Context.NOTIFICATION_SERVICE) as? NotificationManager ?: return false
        return manager.canUseFullScreenIntent()
    }

    private fun batteryUnrestricted(): Boolean {
        val power = activity.getSystemService(Context.POWER_SERVICE) as? PowerManager ?: return false
        return power.isIgnoringBatteryOptimizations(activity.packageName)
    }

    private fun openExactAlarmSettings() {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
            val intent = Intent(
                Settings.ACTION_REQUEST_SCHEDULE_EXACT_ALARM,
                Uri.parse("package:" + activity.packageName),
            )
            if (open(intent)) return
        }
        openAppDetails()
    }

    private fun openNotificationSettings() {
        val intent = Intent(Settings.ACTION_APP_NOTIFICATION_SETTINGS)
            .putExtra(Settings.EXTRA_APP_PACKAGE, activity.packageName)
        if (open(intent)) return
        openAppDetails()
    }

    private fun openBatterySettings() {
        if (open(Intent(Settings.ACTION_IGNORE_BATTERY_OPTIMIZATION_SETTINGS))) return
        openAppDetails()
    }

    private fun openAppDetails() {
        open(Intent(Settings.ACTION_APPLICATION_DETAILS_SETTINGS, Uri.parse("package:" + activity.packageName)))
    }

    private fun open(intent: Intent): Boolean {
        return try {
            intent.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
            activity.startActivity(intent)
            true
        } catch (error: Exception) {
            false
        }
    }
}
