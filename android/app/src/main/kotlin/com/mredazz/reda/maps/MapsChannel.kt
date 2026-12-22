package com.mredazz.reda.maps

import android.app.Activity
import android.content.ActivityNotFoundException
import android.content.Intent
import android.net.Uri
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel

/**
 * فتح مكان في تطبيق خرائط على الموبايل.
 *
 * التطبيق مش بيعمل أي شبكة هنا: بيبني intent بمكان المسجد، وتطبيق الخرائط
 * اللي على الجهاز هو اللي بيفتحه. لو مفيش تطبيق خرائط، بيرجّع false عشان
 * الشاشة تقول للمستخدم الحقيقة بدل ما تفشل في صمت.
 */
class MapsChannel(private val activity: Activity) : MethodChannel.MethodCallHandler {

    companion object {
        private const val CHANNEL = "reda/maps"
    }

    fun attach(messenger: BinaryMessenger) {
        MethodChannel(messenger, CHANNEL).setMethodCallHandler(this)
    }

    override fun onMethodCall(call: MethodCall, result: MethodChannel.Result) {
        if (call.method != "openPlace") {
            result.notImplemented()
            return
        }
        val latitude = call.argument<Double>("latitude")
        val longitude = call.argument<Double>("longitude")
        val label = call.argument<String>("label") ?: ""
        if (latitude == null || longitude == null) {
            result.success(false)
            return
        }
        val coordinates = "$latitude,$longitude"
        val geo = Uri.parse("geo:$coordinates?q=$coordinates(${Uri.encode(label)})")
        if (open(Intent(Intent.ACTION_VIEW, geo))) {
            result.success(true)
            return
        }
        val web = Uri.parse("https://www.google.com/maps/search/?api=1&query=$coordinates")
        result.success(open(Intent(Intent.ACTION_VIEW, web)))
    }

    private fun open(intent: Intent): Boolean {
        return try {
            intent.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
            activity.startActivity(intent)
            true
        } catch (error: ActivityNotFoundException) {
            false
        } catch (error: Exception) {
            false
        }
    }
}
