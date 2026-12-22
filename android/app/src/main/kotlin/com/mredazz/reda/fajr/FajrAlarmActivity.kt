package com.mredazz.reda.fajr

import android.app.Activity
import android.graphics.Color
import android.media.AudioAttributes
import android.media.Ringtone
import android.media.RingtoneManager
import android.os.Build
import android.os.Bundle
import android.os.Handler
import android.os.Looper
import android.view.Gravity
import android.view.WindowManager
import android.widget.Button
import android.widget.LinearLayout
import android.widget.TextView

/**
 * شاشة المنبه اللي بتظهر فوق القفل لما النظام يسمح بإشعارات ملء الشاشة.
 * لو مش مسموح، الإشعار نفسه بيشتغل بصوت المنبه.
 */
class FajrAlarmActivity : Activity() {

    private var ringtone: Ringtone? = null
    private val handler = Handler(Looper.getMainLooper())

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O_MR1) {
            setShowWhenLocked(true)
            setTurnScreenOn(true)
        } else {
            @Suppress("DEPRECATION")
            window.addFlags(
                WindowManager.LayoutParams.FLAG_SHOW_WHEN_LOCKED or
                    WindowManager.LayoutParams.FLAG_TURN_SCREEN_ON,
            )
        }
        window.addFlags(WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON)

        val layout = LinearLayout(this).apply {
            orientation = LinearLayout.VERTICAL
            gravity = Gravity.CENTER
            setBackgroundColor(Color.parseColor("#06211A"))
            setPadding(64, 64, 64, 64)
        }

        layout.addView(
            TextView(this).apply {
                text = "حان وقت الفجر"
                setTextColor(Color.parseColor("#F1D693"))
                textSize = 30f
                gravity = Gravity.CENTER
            },
        )
        layout.addView(
            TextView(this).apply {
                text = "الله أكبر، الصلاة خير من النوم"
                setTextColor(Color.parseColor("#8FB3A6"))
                textSize = 16f
                gravity = Gravity.CENTER
                setPadding(0, 24, 0, 0)
            },
        )
        layout.addView(
            Button(this).apply {
                text = "إيقاف المنبه"
                textSize = 18f
                setOnClickListener { dismissAlarm() }
            },
            LinearLayout.LayoutParams(
                LinearLayout.LayoutParams.WRAP_CONTENT,
                LinearLayout.LayoutParams.WRAP_CONTENT,
            ).apply { topMargin = 56 },
        )

        setContentView(layout)
        startRinging()
        // لو المستخدم نايم ومش لمس الموبايل، الصوت بيقف لوحده بعد ٥ دقايق.
        handler.postDelayed({ stopRinging() }, 5 * 60 * 1000L)
    }

    private fun startRinging() {
        try {
            val uri = RingtoneManager.getDefaultUri(RingtoneManager.TYPE_ALARM)
                ?: RingtoneManager.getDefaultUri(RingtoneManager.TYPE_NOTIFICATION)
            ringtone = RingtoneManager.getRingtone(this, uri)?.apply {
                if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.LOLLIPOP) {
                    audioAttributes = AudioAttributes.Builder()
                        .setUsage(AudioAttributes.USAGE_ALARM)
                        .setContentType(AudioAttributes.CONTENT_TYPE_SONIFICATION)
                        .build()
                }
                play()
            }
        } catch (error: Exception) {
            // مفيش نغمة على الجهاز: الإشعار لسه بيظهر.
        }
    }

    private fun stopRinging() {
        try {
            ringtone?.stop()
        } catch (error: Exception) {
            // خلصت لوحدها.
        }
        ringtone = null
    }

    private fun dismissAlarm() {
        stopRinging()
        FajrAlarmNotifier.cancel(this)
        finish()
    }

    override fun onDestroy() {
        handler.removeCallbacksAndMessages(null)
        stopRinging()
        super.onDestroy()
    }
}
