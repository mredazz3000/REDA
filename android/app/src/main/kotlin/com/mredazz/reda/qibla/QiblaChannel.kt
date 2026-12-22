package com.mredazz.reda.qibla

import android.Manifest
import android.app.Activity
import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import android.hardware.GeomagneticField
import android.hardware.Sensor
import android.hardware.SensorEvent
import android.hardware.SensorEventListener
import android.hardware.SensorManager
import android.location.Location
import android.location.LocationListener
import android.location.LocationManager
import android.net.Uri
import android.os.Build
import android.os.Handler
import android.os.Looper
import android.provider.Settings
import androidx.core.app.ActivityCompat
import androidx.core.content.ContextCompat
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.EventChannel
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel

/**
 * الموقع والبوصلة لشاشة القبلة.
 *
 * كل حاجة هنا بتشتغل محلياً على الجهاز: LocationManager للنظام (من غير خدمات
 * جوجل) و SensorManager للبوصلة. مفيش أي شبكة، فالميزة شغالة أوفلاين.
 */
class QiblaChannel(private val activity: Activity) :
    MethodChannel.MethodCallHandler,
    EventChannel.StreamHandler,
    SensorEventListener {

    companion object {
        private const val METHODS = "reda/qibla"
        private const val COMPASS = "reda/qibla/compass"
        private const val REQUEST_LOCATION = 4101
        private const val PREFS = "reda_qibla"
        private const val KEY_ASKED = "asked"
    }

    private val handler = Handler(Looper.getMainLooper())
    private var pendingPermission: MethodChannel.Result? = null
    private var events: EventChannel.EventSink? = null
    private var sensorManager: SensorManager? = null
    private var rotationSensor: Sensor? = null
    private var listening = false
    private var lastLocation: Location? = null
    private var sensorAccuracy: Int = SensorManager.SENSOR_STATUS_UNRELIABLE
    private var pendingFix: MethodChannel.Result? = null
    private var fixListener: LocationListener? = null
    private var fixTimeout: Runnable? = null

    private val rotationMatrix = FloatArray(9)
    private val orientation = FloatArray(3)

    fun attach(messenger: BinaryMessenger) {
        MethodChannel(messenger, METHODS).setMethodCallHandler(this)
        EventChannel(messenger, COMPASS).setStreamHandler(this)
    }

    fun dispose() {
        stopCompass()
        clearFixRequest()
        pendingPermission = null
        events = null
    }

    override fun onMethodCall(call: MethodCall, result: MethodChannel.Result) {
        when (call.method) {
            "checkPermission" -> result.success(permissionStatus())
            "requestPermission" -> requestPermission(result)
            "lastKnownLocation" -> result.success(lastKnownLocation()?.let { fixMap(it) })
            "requestLocation" -> {
                val timeout = (call.argument<Int>("timeoutMillis") ?: 20000).toLong()
                requestFreshLocation(result, timeout)
            }
            "hasCompass" -> result.success(compassSensor() != null)
            "openAppSettings" -> {
                openSettings(Intent(Settings.ACTION_APPLICATION_DETAILS_SETTINGS, Uri.parse("package:" + activity.packageName)))
                result.success(null)
            }
            "openLocationSettings" -> {
                openSettings(Intent(Settings.ACTION_LOCATION_SOURCE_SETTINGS))
                result.success(null)
            }
            else -> result.notImplemented()
        }
    }

    // ---------------------------------------------------------------- permissions

    private fun hasLocationPermission(): Boolean {
        val fine = ContextCompat.checkSelfPermission(activity, Manifest.permission.ACCESS_FINE_LOCATION)
        val coarse = ContextCompat.checkSelfPermission(activity, Manifest.permission.ACCESS_COARSE_LOCATION)
        return fine == PackageManager.PERMISSION_GRANTED || coarse == PackageManager.PERMISSION_GRANTED
    }

    private fun locationServicesEnabled(): Boolean {
        val manager = activity.getSystemService(Context.LOCATION_SERVICE) as? LocationManager ?: return false
        return try {
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.P) {
                manager.isLocationEnabled
            } else {
                manager.isProviderEnabled(LocationManager.GPS_PROVIDER) ||
                    manager.isProviderEnabled(LocationManager.NETWORK_PROVIDER)
            }
        } catch (error: Exception) {
            false
        }
    }

    /** الحالة اللي الشاشة بتفهمها: granted / denied / deniedForever / serviceDisabled. */
    private fun permissionStatus(): String {
        if (!hasLocationPermission()) {
            val asked = activity.getSharedPreferences(PREFS, Context.MODE_PRIVATE).getBoolean(KEY_ASKED, false)
            val rationale = ActivityCompat.shouldShowRequestPermissionRationale(
                activity,
                Manifest.permission.ACCESS_FINE_LOCATION,
            )
            return if (asked && !rationale) "deniedForever" else "denied"
        }
        return if (locationServicesEnabled()) "granted" else "serviceDisabled"
    }

    private fun requestPermission(result: MethodChannel.Result) {
        if (hasLocationPermission()) {
            result.success(permissionStatus())
            return
        }
        if (pendingPermission != null) {
            result.error("busy", "في طلب صلاحية شغال بالفعل.", null)
            return
        }
        pendingPermission = result
        activity.getSharedPreferences(PREFS, Context.MODE_PRIVATE).edit().putBoolean(KEY_ASKED, true).apply()
        ActivityCompat.requestPermissions(
            activity,
            arrayOf(Manifest.permission.ACCESS_FINE_LOCATION, Manifest.permission.ACCESS_COARSE_LOCATION),
            REQUEST_LOCATION,
        )
    }

    fun onRequestPermissionsResult(requestCode: Int) {
        if (requestCode != REQUEST_LOCATION) return
        val pending = pendingPermission ?: return
        pendingPermission = null
        pending.success(permissionStatus())
        if (hasLocationPermission()) lastKnownLocation()
    }

    // ---------------------------------------------------------------- location

    private fun lastKnownLocation(): Location? {
        if (!hasLocationPermission()) return null
        val manager = activity.getSystemService(Context.LOCATION_SERVICE) as? LocationManager ?: return null
        var best: Location? = null
        for (provider in listOf(LocationManager.GPS_PROVIDER, LocationManager.NETWORK_PROVIDER, LocationManager.PASSIVE_PROVIDER)) {
            val candidate = try {
                manager.getLastKnownLocation(provider)
            } catch (error: Exception) {
                null
            }
            if (candidate == null) continue
            if (best == null || candidate.time > best.time) best = candidate
        }
        if (best != null) lastLocation = best
        return best
    }

    private fun requestFreshLocation(result: MethodChannel.Result, timeoutMillis: Long) {
        if (!hasLocationPermission()) {
            result.error("permission_denied", "صلاحية الموقع مرفوضة.", null)
            return
        }
        val manager = activity.getSystemService(Context.LOCATION_SERVICE) as? LocationManager
        if (manager == null || !locationServicesEnabled()) {
            result.error("services_disabled", "خدمات الموقع مقفولة من إعدادات الموبايل.", null)
            return
        }
        clearFixRequest()
        pendingFix = result

        val providers = listOf(LocationManager.GPS_PROVIDER, LocationManager.NETWORK_PROVIDER).filter {
            try {
                manager.isProviderEnabled(it)
            } catch (error: Exception) {
                false
            }
        }
        if (providers.isEmpty()) {
            finishFix(null, "services_disabled", "مفيش مصدر موقع شغال على الموبايل.")
            return
        }

        val listener = object : LocationListener {
            override fun onLocationChanged(location: Location) {
                lastLocation = location
                finishFix(location, null, null)
            }
        }
        fixListener = listener
        try {
            for (provider in providers) {
                manager.requestLocationUpdates(provider, 0L, 0f, listener, Looper.getMainLooper())
            }
        } catch (error: SecurityException) {
            finishFix(null, "permission_denied", "صلاحية الموقع مرفوضة.")
            return
        } catch (error: Exception) {
            finishFix(null, "location_unavailable", "مقدرناش نطلب موقع من النظام.")
            return
        }

        val timeout = Runnable {
            finishFix(null, "location_unavailable", "مقدرناش نحدد موقعك في الوقت المتاح.")
        }
        fixTimeout = timeout
        handler.postDelayed(timeout, timeoutMillis)
    }

    private fun finishFix(location: Location?, code: String?, message: String?) {
        val pending = pendingFix
        clearFixRequest()
        if (pending == null) return
        if (location != null) {
            pending.success(fixMap(location))
        } else {
            pending.error(code ?: "location_unavailable", message ?: "مفيش موقع.", null)
        }
    }

    private fun clearFixRequest() {
        val manager = activity.getSystemService(Context.LOCATION_SERVICE) as? LocationManager
        fixListener?.let { listener ->
            try {
                manager?.removeUpdates(listener)
            } catch (error: Exception) {
                // مفيش حاجة نعملها: الطلب اتلغى خلاص.
            }
        }
        fixListener = null
        fixTimeout?.let { handler.removeCallbacks(it) }
        fixTimeout = null
        pendingFix = null
    }

    private fun fixMap(location: Location): Map<String, Any?> = mapOf(
        "latitude" to location.latitude,
        "longitude" to location.longitude,
        "accuracy" to location.accuracy.toDouble(),
        "timestampMillis" to location.time,
    )

    // ---------------------------------------------------------------- compass

    private fun compassSensor(): Sensor? {
        val manager = activity.getSystemService(Context.SENSOR_SERVICE) as? SensorManager ?: return null
        return manager.getDefaultSensor(Sensor.TYPE_ROTATION_VECTOR)
    }

    override fun onListen(arguments: Any?, sink: EventChannel.EventSink?) {
        events = sink
        startCompass()
    }

    override fun onCancel(arguments: Any?) {
        events = null
        stopCompass()
    }

    private fun startCompass() {
        if (listening) return
        val manager = activity.getSystemService(Context.SENSOR_SERVICE) as? SensorManager ?: return
        val sensor = manager.getDefaultSensor(Sensor.TYPE_ROTATION_VECTOR) ?: return
        sensorManager = manager
        rotationSensor = sensor
        manager.registerListener(this, sensor, SensorManager.SENSOR_DELAY_GAME)
        listening = true
    }

    private fun stopCompass() {
        if (!listening) return
        sensorManager?.unregisterListener(this)
        listening = false
        rotationSensor = null
    }

    override fun onSensorChanged(event: SensorEvent) {
        if (event.sensor.type != Sensor.TYPE_ROTATION_VECTOR) return
        SensorManager.getRotationMatrixFromVector(rotationMatrix, event.values)
        SensorManager.getOrientation(rotationMatrix, orientation)
        val magnetic = ((Math.toDegrees(orientation[0].toDouble()) % 360.0) + 360.0) % 360.0
        val declination = declination()
        val heading = if (declination != null) ((magnetic + declination) % 360.0 + 360.0) % 360.0 else magnetic
        events?.success(
            mapOf(
                "heading" to heading,
                "magnetic" to magnetic,
                "accuracy" to accuracyName(sensorAccuracy),
                "declination" to declination,
            ),
        )
    }

    override fun onAccuracyChanged(sensor: Sensor?, accuracy: Int) {
        sensorAccuracy = accuracy
    }

    /** الفرق بين الشمال المغناطيسي والحقيقي في مكانك، من آخر موقع معروف. */
    private fun declination(): Double? {
        val location = lastLocation ?: return null
        val altitude = if (location.hasAltitude()) location.altitude.toFloat() else 0f
        return GeomagneticField(
            location.latitude.toFloat(),
            location.longitude.toFloat(),
            altitude,
            System.currentTimeMillis(),
        ).declination.toDouble()
    }

    private fun accuracyName(accuracy: Int): String = when (accuracy) {
        SensorManager.SENSOR_STATUS_ACCURACY_HIGH -> "high"
        SensorManager.SENSOR_STATUS_ACCURACY_MEDIUM -> "medium"
        SensorManager.SENSOR_STATUS_ACCURACY_LOW -> "low"
        else -> "unreliable"
    }

    private fun openSettings(intent: Intent) {
        try {
            intent.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
            activity.startActivity(intent)
        } catch (error: Exception) {
            // مفيش شاشة إعدادات مطابقة على الجهاز ده.
        }
    }
}
