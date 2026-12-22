package com.mredazz.reda.adhan

import android.Manifest
import android.app.Activity
import android.app.NotificationManager
import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import android.net.Uri
import android.os.Build
import android.provider.Settings
import androidx.core.app.ActivityCompat
import androidx.core.content.ContextCompat
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel

/**
 * القناة اللي شاشة الأذان بتكلّم بيها أندرويد: الحالة، التسجيل، الإلغاء،
 * سماع الأذان، والأذون. كل رد بيرجّع حالة حقيقية من النظام، مش تخمين.
 */
class AdhanChannel(private val activity: Activity) : MethodChannel.MethodCallHandler {

    companion object {
        private const val CHANNEL = "reda/adhan"
        private const val REQUEST_NOTIFICATIONS = 4301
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
                AdhanScheduler.cancel(activity)
                result.success(statusMap())
            }
            "playNow" -> {
                val voice = AdhanAssets.normalize(call.argument<String>("voice"))
                AdhanService.play(
                    activity,
                    "تجربة",
                    "تجربة",
                    AdhanScheduler.ringThroughSilent(activity),
                    voice,
                )
                result.success(
                    statusMap() + mapOf("playing" to true, "playingVoice" to voice),
                )
            }
            "stop" -> {
                AdhanService.stop(activity)
                result.success(statusMap() + mapOf("playing" to false))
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
            "openDndSettings" -> {
                open(Intent(Settings.ACTION_NOTIFICATION_POLICY_ACCESS_SETTINGS))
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
        val raw = call.argument<List<*>>("slots")
        if (raw == null) {
            result.error("bad_slots", "مفيش مواقيت اتبعتت للتسجيل.", null)
            return
        }
        val ringThrough = call.argument<Boolean>("ringThroughSilent") ?: false
        if (!AdhanScheduler.canScheduleExact(activity)) {
            result.error(
                "exact_alarm_denied",
                "إذن «المنبهات والتنبيهات» مش مفعّل، فالنظام هيرفض الأذان الدقيق. "
                    + "افتحه من إعدادات أندرويد.",
                null,
            )
            return
        }
        val slots = mutableListOf<Map<String, Any>>()
        for (item in raw) {
            val slot = item as? Map<*, *> ?: continue
            val prayer = slot["prayer"] as? String ?: continue
            val at = (slot["at"] as? Number)?.toLong() ?: continue
            slots.add(
                mapOf(
                    "prayer" to prayer,
                    "name" to ((slot["name"] as? String) ?: prayer),
                    "at" to at,
                ),
            )
        }
        if (slots.isEmpty()) {
            result.error("bad_slots", "مفيش أذان جاي في المواقيت اللي وصلت.", null)
            return
        }
        try {
            AdhanScheduler.schedule(activity, slots, ringThrough)
        } catch (error: SecurityException) {
            result.error(
                "exact_alarm_denied",
                "النظام رفض تسجيل الأذان لأن إذن «المنبهات والتنبيهات» مش مفعّل.",
                null,
            )
            return
        } catch (error: Exception) {
            result.error("unknown", "حصل خطأ وإحنا بنسجّل الأذان: ${error.message}", null)
            return
        }
        result.success(statusMap())
    }

    private fun statusMap(): Map<String, Any?> {
        val next = AdhanScheduler.nextSlot(activity)
        return mapOf(
            "enabled" to AdhanScheduler.isEnabled(activity),
            "exactAlarmAllowed" to AdhanScheduler.canScheduleExact(activity),
            "exactAlarmSupported" to (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S),
            "notificationsGranted" to notificationsGranted(),
            "dndAccess" to dndAccess(),
            "ringThroughSilent" to AdhanScheduler.ringThroughSilent(activity),
            "scheduledCount" to AdhanScheduler.scheduledCount(activity),
            "nextAt" to next?.get("at"),
            "nextPrayer" to next?.get("name"),
            "playing" to AdhanService.isPlaying(),
            "playingVoice" to AdhanService.currentVoice(),
        )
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

    private fun dndAccess(): Boolean {
        val manager = activity.getSystemService(Context.NOTIFICATION_SERVICE) as? NotificationManager
            ?: return false
        return manager.isNotificationPolicyAccessGranted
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
        open(
            Intent(
                Settings.ACTION_APPLICATION_DETAILS_SETTINGS,
                Uri.parse("package:" + activity.packageName),
            ),
        )
    }

    private fun open(intent: Intent): Boolean = try {
        intent.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
        activity.startActivity(intent)
        true
    } catch (error: Exception) {
        false
    }
}
