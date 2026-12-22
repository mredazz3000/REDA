package com.mredazz.reda.wallpaper

import android.Manifest
import android.app.Activity
import android.content.ContentValues
import android.content.pm.PackageManager
import android.media.MediaScannerConnection
import android.os.Build
import android.os.Environment
import android.provider.MediaStore
import androidx.core.app.ActivityCompat
import androidx.core.content.ContextCompat
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import java.io.File

/**
 * حفظ صورة الخلفية في صور الموبايل.
 *
 * أندرويد ١٠+ بيستخدم MediaStore، فمفيش صلاحية مطلوبة. الإصدارات الأقدم
 * بتحتاج صلاحية الكتابة، وبتتطلب وقت الحفظ نفسه بس، مش وقت تشغيل التطبيق.
 */
class WallpaperChannel(private val activity: Activity) : MethodChannel.MethodCallHandler {

    companion object {
        private const val CHANNEL = "reda/wallpaper"
        private const val REQUEST_WRITE = 4202
        private const val FOLDER = "REDA"
    }

    private var pendingBytes: ByteArray? = null
    private var pendingName: String? = null
    private var pendingResult: MethodChannel.Result? = null

    fun attach(messenger: BinaryMessenger) {
        MethodChannel(messenger, CHANNEL).setMethodCallHandler(this)
    }

    fun dispose() {
        pendingResult = null
        pendingBytes = null
        pendingName = null
    }

    override fun onMethodCall(call: MethodCall, result: MethodChannel.Result) {
        when (call.method) {
            "saveImage" -> {
                val bytes = call.argument<ByteArray>("bytes")
                val name = call.argument<String>("fileName") ?: "reda-wallpaper.png"
                if (bytes == null || bytes.isEmpty()) {
                    result.error("failed", "مفيش صورة تتحفظ.", null)
                    return
                }
                save(bytes, name, result)
            }
            else -> result.notImplemented()
        }
    }

    private fun save(bytes: ByteArray, name: String, result: MethodChannel.Result) {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
            saveToMediaStore(bytes, name, result)
            return
        }
        if (!hasWritePermission()) {
            requestWrite(bytes, name, result)
            return
        }
        saveToPublicPictures(bytes, name, result)
    }

    private fun saveToMediaStore(bytes: ByteArray, name: String, result: MethodChannel.Result) {
        val resolver = activity.contentResolver
        val values = ContentValues().apply {
            put(MediaStore.Images.Media.DISPLAY_NAME, name)
            put(MediaStore.Images.Media.MIME_TYPE, "image/png")
            put(
                MediaStore.Images.Media.RELATIVE_PATH,
                "${Environment.DIRECTORY_PICTURES}/$FOLDER",
            )
            put(MediaStore.Images.Media.IS_PENDING, 1)
        }
        val uri = try {
            resolver.insert(MediaStore.Images.Media.EXTERNAL_CONTENT_URI, values)
        } catch (error: Exception) {
            null
        }
        if (uri == null) {
            result.error("failed", "مقدرناش نجهّز مكان للصورة في صور الموبايل.", null)
            return
        }
        try {
            resolver.openOutputStream(uri)?.use { stream -> stream.write(bytes) }
                ?: throw IllegalStateException("no output stream")
            val done = ContentValues().apply { put(MediaStore.Images.Media.IS_PENDING, 0) }
            resolver.update(uri, done, null, null)
            result.success(mapOf("path" to "${Environment.DIRECTORY_PICTURES}/$FOLDER/$name"))
        } catch (error: Exception) {
            try {
                resolver.delete(uri, null, null)
            } catch (_: Exception) {
                // مفيش حاجة نعملها: الصورة الناقصة هتتشال لوحدها.
            }
            result.error(errorCode(error), "الصورة ما اتحفظتش في الصور. جرّب تاني.", null)
        }
    }

    private fun saveToPublicPictures(bytes: ByteArray, name: String, result: MethodChannel.Result) {
        val directory = File(Environment.getExternalStoragePublicDirectory(Environment.DIRECTORY_PICTURES), FOLDER)
        if (!directory.exists() && !directory.mkdirs()) {
            result.error("failed", "مقدرناش نعمل مجلد الصور.", null)
            return
        }
        val file = File(directory, name)
        try {
            file.outputStream().use { stream -> stream.write(bytes) }
            MediaScannerConnection.scanFile(activity, arrayOf(file.absolutePath), arrayOf("image/png"), null)
            result.success(mapOf("path" to "Pictures/$FOLDER/$name"))
        } catch (error: Exception) {
            result.error(errorCode(error), "الصورة ما اتحفظتش في الصور. جرّب تاني.", null)
        }
    }

    private fun errorCode(error: Exception): String {
        val message = error.message ?: ""
        return if (message.contains("ENOSPC") || message.contains("No space")) "no_space" else "failed"
    }

    private fun hasWritePermission(): Boolean =
        ContextCompat.checkSelfPermission(activity, Manifest.permission.WRITE_EXTERNAL_STORAGE) ==
            PackageManager.PERMISSION_GRANTED

    private fun requestWrite(bytes: ByteArray, name: String, result: MethodChannel.Result) {
        if (pendingResult != null) {
            result.error("busy", "في طلب صلاحية شغال بالفعل.", null)
            return
        }
        pendingBytes = bytes
        pendingName = name
        pendingResult = result
        ActivityCompat.requestPermissions(
            activity,
            arrayOf(Manifest.permission.WRITE_EXTERNAL_STORAGE),
            REQUEST_WRITE,
        )
    }

    fun onRequestPermissionsResult(requestCode: Int) {
        if (requestCode != REQUEST_WRITE) return
        val result = pendingResult ?: return
        val bytes = pendingBytes
        val name = pendingName
        pendingResult = null
        pendingBytes = null
        pendingName = null
        if (bytes == null || name == null) {
            result.error("failed", "الصورة ما اتحفظتش. جرّب تاني.", null)
            return
        }
        if (!hasWritePermission()) {
            result.error(
                "permission_denied",
                "التطبيق مش مسموح له يحفظ صور على الموبايل. اسمح بالصلاحية من إعدادات التطبيق.",
                null,
            )
            return
        }
        saveToPublicPictures(bytes, name, result)
    }
}
