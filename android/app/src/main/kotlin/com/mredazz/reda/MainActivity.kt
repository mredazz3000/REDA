package com.mredazz.reda

import com.ryanheise.audioservice.AudioServiceActivity
import io.flutter.embedding.engine.FlutterEngine
import com.mredazz.reda.fajr.FajrChannel
import com.mredazz.reda.maps.MapsChannel
import com.mredazz.reda.qibla.QiblaChannel
import com.mredazz.reda.wallpaper.WallpaperChannel

// AudioServiceActivity هو FlutterActivity نفسه بس بيعرّف خدمة الصوت،
// فقنوات الفجر والقبلة بتتظبط زي ما هي في configureFlutterEngine.
class MainActivity : AudioServiceActivity() {

    private var qibla: QiblaChannel? = null
    private var fajr: FajrChannel? = null
    private var maps: MapsChannel? = null
    private var wallpaper: WallpaperChannel? = null

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        val messenger = flutterEngine.dartExecutor.binaryMessenger
        qibla = QiblaChannel(this).also { it.attach(messenger) }
        fajr = FajrChannel(this).also { it.attach(messenger) }
        maps = MapsChannel(this).also { it.attach(messenger) }
        wallpaper = WallpaperChannel(this).also { it.attach(messenger) }
    }

    override fun onRequestPermissionsResult(
        requestCode: Int,
        permissions: Array<out String>,
        grantResults: IntArray,
    ) {
        super.onRequestPermissionsResult(requestCode, permissions, grantResults)
        qibla?.onRequestPermissionsResult(requestCode)
        fajr?.onRequestPermissionsResult(requestCode)
        wallpaper?.onRequestPermissionsResult(requestCode)
    }

    override fun onDestroy() {
        qibla?.dispose()
        qibla = null
        fajr = null
        wallpaper?.dispose()
        wallpaper = null
        maps = null
        super.onDestroy()
    }
}
