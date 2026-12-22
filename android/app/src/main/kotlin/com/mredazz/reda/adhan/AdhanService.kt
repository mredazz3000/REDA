package com.mredazz.reda.adhan

import android.app.NotificationManager
import android.app.Service
import android.content.Context
import android.content.Intent
import android.content.pm.ServiceInfo
import android.content.res.AssetFileDescriptor
import android.media.AudioAttributes
import android.media.AudioFocusRequest
import android.media.AudioManager
import android.media.MediaPlayer
import android.os.Build
import android.os.Handler
import android.os.IBinder
import android.os.Looper
import android.os.PowerManager
import androidx.core.app.ServiceCompat
import java.io.File

/**
 * بيشغّل الأذان نفسه.
 *
 * ليه خدمة في المقدمة مش مجرد تشغيل من الريسيفر؟ لأن أندرويد ١٥ مش بيسمح
 * بطلب تركيز الصوت غير لو التطبيق في المقدمة أو شغال خدمة في المقدمة،
 * ولأن النظام بيقدر يقتل عملية الريسيفر في أي لحظة بعد ما ترجع. الخدمة
 * مضمونة وتقدر تقفل نفسها في أي لحظة.
 *
 * الخدمة بتتقفل بضغطة واحدة: الإشعار فيه زرار واحد، والزرار بيبعت ACTION_STOP
 * اللي بيوقف المشغّل ويفرج عن كل حاجة على طول، مش بعد الفقرة الجاية.
 */
class AdhanService : Service() {

    companion object {
        const val ACTION_PLAY = "com.mredazz.reda.adhan.PLAY"
        const val ACTION_STOP = "com.mredazz.reda.adhan.STOP"
        const val EXTRA_PRAYER = "prayer"
        const val EXTRA_NAME = "name"
        const val EXTRA_RING_THROUGH = "ringThrough"
        const val EXTRA_VOICE = "voice"

        private const val MAX_PLAYBACK_MS = 5 * 60 * 1000L

        @Volatile
        private var playing = false

        @Volatile
        private var playingVoice: String? = null

        fun isPlaying(): Boolean = playing

        fun currentVoice(): String? = playingVoice

        fun play(
            context: Context,
            prayer: String,
            name: String,
            ringThrough: Boolean,
            voice: String,
        ) {
            val intent = Intent(context, AdhanService::class.java)
                .setAction(ACTION_PLAY)
                .putExtra(EXTRA_PRAYER, prayer)
                .putExtra(EXTRA_NAME, name)
                .putExtra(EXTRA_RING_THROUGH, ringThrough)
                .putExtra(EXTRA_VOICE, voice)
            try {
                androidx.core.content.ContextCompat.startForegroundService(context, intent)
            } catch (error: Exception) {
                AdhanNotifier.showQuiet(context, prayer, name)
            }
        }

        fun stop(context: Context) {
            try {
                context.startService(
                    Intent(context, AdhanService::class.java).setAction(ACTION_STOP),
                )
            } catch (error: Exception) {
                // مفيش خدمة شغالة: مفيش حاجة تتقفل.
            }
        }
    }

    private var player: MediaPlayer? = null
    private var wakeLock: PowerManager.WakeLock? = null
    private var focusRequest: AudioFocusRequest? = null
    private var previousInterruptionFilter: Int? = null
    private var ringThrough = false
    private var voice = AdhanAssets.DEFAULT
    private var prayerName = ""
    private var stopping = false
    private val handler = Handler(Looper.getMainLooper())

    override fun onBind(intent: Intent?): IBinder? = null

    override fun onStartCommand(intent: Intent?, flags: Int, startId: Int): Int {
        if (intent?.action == ACTION_STOP) {
            finish()
            return START_NOT_STICKY
        }
        val prayer = intent?.getStringExtra(EXTRA_PRAYER) ?: ""
        val name = intent?.getStringExtra(EXTRA_NAME) ?: prayer
        prayerName = name
        ringThrough = intent?.getBooleanExtra(EXTRA_RING_THROUGH, false) ?: false
        voice = AdhanAssets.normalize(intent?.getStringExtra(EXTRA_VOICE))

        ServiceCompat.startForeground(
            this,
            AdhanNotifier.NOTIFICATION_PLAYING,
            AdhanNotifier.playing(this, name),
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
                ServiceInfo.FOREGROUND_SERVICE_TYPE_MEDIA_PLAYBACK
            } else {
                0
            },
        )

        if (player == null) startPlayback()
        return START_NOT_STICKY
    }

    private fun startPlayback() {
        applyDndOverride()
        acquireWakeLock()
        requestAudioFocus()
        try {
            val mediaPlayer = MediaPlayer()
            mediaPlayer.setAudioAttributes(audioAttributes())
            mediaPlayer.isLooping = false
            prepareSource(mediaPlayer)
            mediaPlayer.setOnCompletionListener { finish() }
            mediaPlayer.setOnErrorListener { _, _, _ ->
                failPlayback()
                true
            }
            mediaPlayer.prepare()
            mediaPlayer.start()
            player = mediaPlayer
            playing = true
            playingVoice = voice
            handler.postDelayed({ finish() }, MAX_PLAYBACK_MS)
        } catch (error: Exception) {
            failPlayback()
        }
    }

    /** الملف مدمج في التطبيق، فمفيش أي اعتماد على النت أو على تنزيل. */
    private fun prepareSource(mediaPlayer: MediaPlayer) {
        val descriptor: AssetFileDescriptor? = try {
            assets.openFd(voice)
        } catch (error: Exception) {
            null
        }
        if (descriptor != null) {
            descriptor.use {
                mediaPlayer.setDataSource(it.fileDescriptor, it.startOffset, it.length)
            }
            return
        }
        // لو النظام ضغط الملف جوه الـAPK، بننسخه لملف مؤقت مرة واحدة.
        val cached = File(cacheDir, voice.substringAfterLast('/'))
        if (!cached.exists() || cached.length() == 0L) {
            assets.open(voice).use { input ->
                cached.outputStream().use { output -> input.copyTo(output) }
            }
        }
        mediaPlayer.setDataSource(cached.absolutePath)
    }

    /**
     * الصوت مشتغلش: بنقفل بهدوء، وبنقول للمستخدم إن الصلاة دخلت وإن الأذان
     * مشتغلش — مش بنبدّل صوت تاني من غير ما نقول.
     */
    private fun failPlayback() {
        try {
            AdhanNotifier.showNotice(
                this,
                prayerName,
                "الأذان مشتغلش: ملف الصوت مش موجود في التطبيق. جرّب تختار صوت تاني من شاشة الأذان.",
            )
        } catch (error: Exception) {
            // مفيش صلاحية إشعارات: مفيش حاجة تانية نقولها.
        }
        finish()
    }

    private fun audioAttributes(): AudioAttributes {
        val usage = if (ringThrough) {
            // صوت المنبه بيعيش الصامت العادي و«عدم الإزعاج» اللي بيسمح بالمنبهات.
            AudioAttributes.USAGE_ALARM
        } else {
            // الوضع العادي: زي أي صوت ميديا، بيحترم صامت الموبايل وعدمه.
            AudioAttributes.USAGE_MEDIA
        }
        return AudioAttributes.Builder()
            .setUsage(usage)
            .setContentType(AudioAttributes.CONTENT_TYPE_SPEECH)
            .build()
    }

    /**
     * «الصامت التام» في عدم الإزعاج بيكتم كل المسارات، حتى المنبه. الطريقة
     * الوحيدة إن الأذان يرن فيه هي إن التطبيق يغيّر وضع المقاطعة مؤقتًا،
     * وده محتاج صلاحية «الوصول إلى وضع عدم الإزعاج». بنرجّع الوضع زي ما كان
     * أول ما الأذان يخلص أو يتقفل.
     */
    private fun applyDndOverride() {
        if (!ringThrough) return
        val manager = getSystemService(NotificationManager::class.java) ?: return
        if (!manager.isNotificationPolicyAccessGranted) return
        val current = manager.currentInterruptionFilter
        if (current == NotificationManager.INTERRUPTION_FILTER_ALL) return
        previousInterruptionFilter = current
        try {
            manager.setInterruptionFilter(NotificationManager.INTERRUPTION_FILTER_ALL)
        } catch (error: Exception) {
            previousInterruptionFilter = null
        }
    }

    private fun restoreDnd() {
        val previous = previousInterruptionFilter ?: return
        previousInterruptionFilter = null
        val manager = getSystemService(NotificationManager::class.java) ?: return
        try {
            manager.setInterruptionFilter(previous)
        } catch (error: Exception) {
            // الصلاحية اتشالت في النص: الوضع هيفضل زي ما هو.
        }
    }

    private fun requestAudioFocus() {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.O) return
        val manager = getSystemService(AudioManager::class.java) ?: return
        val request = AudioFocusRequest.Builder(AudioManager.AUDIOFOCUS_GAIN_TRANSIENT)
            .setAudioAttributes(audioAttributes())
            .setWillPauseWhenDucked(false)
            .setOnAudioFocusChangeListener { }
            .build()
        focusRequest = request
        manager.requestAudioFocus(request)
    }

    private fun abandonAudioFocus() {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.O) return
        val manager = getSystemService(AudioManager::class.java) ?: return
        focusRequest?.let { manager.abandonAudioFocusRequest(it) }
        focusRequest = null
    }

    private fun acquireWakeLock() {
        val power = getSystemService(PowerManager::class.java) ?: return
        val lock = power.newWakeLock(PowerManager.PARTIAL_WAKE_LOCK, "REDA:adhan")
        lock.setReferenceCounted(false)
        lock.acquire(MAX_PLAYBACK_MS + 30_000L)
        wakeLock = lock
    }

    private fun releaseWakeLock() {
        val lock = wakeLock ?: return
        wakeLock = null
        try {
            if (lock.isHeld) lock.release()
        } catch (error: Exception) {
            // خلصت لوحدها.
        }
    }

    private fun finish() {
        if (stopping) return
        stopping = true
        handler.removeCallbacksAndMessages(null)
        try {
            player?.stop()
        } catch (error: Exception) {
            // المشغّل ممكن يكون خلص لوحده.
        }
        try {
            player?.release()
        } catch (error: Exception) {
            // اتفرج عنه بالفعل.
        }
        player = null
        playing = false
        playingVoice = null
        abandonAudioFocus()
        restoreDnd()
        releaseWakeLock()
        AdhanNotifier.cancel(this)
        stopForeground(STOP_FOREGROUND_REMOVE)
        stopSelf()
    }

    override fun onDestroy() {
        if (!stopping) {
            stopping = true
            handler.removeCallbacksAndMessages(null)
            try {
                player?.stop()
                player?.release()
            } catch (error: Exception) {
                // مفيش حاجة شغالة.
            }
            player = null
            playing = false
            playingVoice = null
            abandonAudioFocus()
            restoreDnd()
            releaseWakeLock()
            AdhanNotifier.cancel(this)
        }
        super.onDestroy()
    }
}
