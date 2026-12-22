package com.mredazz.reda

import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import com.mredazz.reda.fajr.FajrChannel
import com.mredazz.reda.qibla.QiblaChannel

class MainActivity : FlutterActivity() {

    private var qibla: QiblaChannel? = null
    private var fajr: FajrChannel? = null

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        val messenger = flutterEngine.dartExecutor.binaryMessenger
        qibla = QiblaChannel(this).also { it.attach(messenger) }
        fajr = FajrChannel(this).also { it.attach(messenger) }
    }

    override fun onRequestPermissionsResult(
        requestCode: Int,
        permissions: Array<out String>,
        grantResults: IntArray,
    ) {
        super.onRequestPermissionsResult(requestCode, permissions, grantResults)
        qibla?.onRequestPermissionsResult(requestCode)
        fajr?.onRequestPermissionsResult(requestCode)
    }

    override fun onDestroy() {
        qibla?.dispose()
        qibla = null
        fajr = null
        super.onDestroy()
    }
}
