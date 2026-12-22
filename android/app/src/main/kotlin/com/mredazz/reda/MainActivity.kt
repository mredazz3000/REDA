package com.mredazz.reda

import android.os.Build
import com.ryanheise.audioservice.AudioServiceActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import com.mredazz.reda.adhan.AdhanChannel
import com.mredazz.reda.fajr.FajrChannel
import com.mredazz.reda.maps.MapsChannel
import com.mredazz.reda.qibla.QiblaChannel
import com.mredazz.reda.wallpaper.WallpaperChannel

// AudioServiceActivity هو FlutterActivity نفسه بس بيعرّف خدمة الصوت،
// فقنوات الفجر والقبلة بتتظبط زي ما هي في configureFlutterEngine.
class MainActivity : AudioServiceActivity() {

    private var qibla: QiblaChannel? = null
    private var fajr: FajrChannel? = null
    private var adhan: AdhanChannel? = null
    private var maps: MapsChannel? = null
    private var wallpaper: WallpaperChannel? = null

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        val messenger = flutterEngine.dartExecutor.binaryMessenger
        qibla = QiblaChannel(this).also { it.attach(messenger) }
        fajr = FajrChannel(this).also { it.attach(messenger) }
        adhan = AdhanChannel(this).also { it.attach(messenger) }
        maps = MapsChannel(this).also { it.attach(messenger) }
        wallpaper = WallpaperChannel(this).also { it.attach(messenger) }
        MethodChannel(messenger, "reda/app-info").setMethodCallHandler { call, result ->
            if (call.method != "getAppVersion") {
                result.notImplemented()
            } else {
                try {
                    val info = packageManager.getPackageInfo(packageName, 0)
                    @Suppress("DEPRECATION")
                    val legacyVersionCode = info.versionCode
                    val buildNumber = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.P) {
                        info.longVersionCode
                    } else {
                        legacyVersionCode.toLong()
                    }
                    result.success(mapOf(
                        "version" to (info.versionName ?: ""),
                        "buildNumber" to buildNumber.toString(),
                    ))
                } catch (error: Exception) {
                    result.error("package_info", "Could not read installed app version.", null)
                }
            }
        }
    }

    override fun onRequestPermissionsResult(
        requestCode: Int,
        permissions: Array<out String>,
        grantResults: IntArray,
    ) {
        super.onRequestPermissionsResult(requestCode, permissions, grantResults)
        qibla?.onRequestPermissionsResult(requestCode)
        fajr?.onRequestPermissionsResult(requestCode)
        adhan?.onRequestPermissionsResult(requestCode)
        wallpaper?.onRequestPermissionsResult(requestCode)
    }

    override fun onDestroy() {
        qibla?.dispose()
        qibla = null
        fajr = null
        adhan = null
        wallpaper?.dispose()
        wallpaper = null
        maps = null
        super.onDestroy()
    }
}
