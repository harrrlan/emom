package com.harlan.emom

import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.app.Service
import android.content.Intent
import android.media.AudioAttributes
import android.media.MediaPlayer
import android.os.Build
import android.os.Handler
import android.os.IBinder
import android.os.Looper
import android.os.PowerManager
import android.os.SystemClock
import io.flutter.FlutterInjector
import java.io.File
import java.io.RandomAccessFile
import java.nio.ByteBuffer
import java.nio.ByteOrder
import java.util.Locale

/** Each interval contains its launch riff and 3/2/1 cues, including off-screen. */
class WorkoutAudioService : Service() {
    companion object {
        var onFinished: (() -> Unit)? = null
        var onReady: (() -> Unit)? = null
        var onStartError: ((String) -> Unit)? = null
        private const val CHANNEL = "workout_playback"
        private const val NOTIFICATION = 7341
    }

    private val handler = Handler(Looper.getMainLooper())
    private var player: MediaPlayer? = null
    private var soundsEnabled = true
    private var roundSeconds = 60
    private var currentRoundSeconds = 60
    private var rounds = 20
    private var currentRound = 1
    private var segmentEnd = 0L
    private var preparing = true
    private var finishing = false
    private var playbackGeneration = 0
    private var cpuLock: PowerManager.WakeLock? = null

    override fun onBind(intent: Intent?): IBinder? = null

    override fun onStartCommand(intent: Intent?, flags: Int, startId: Int): Int {
        when (intent?.action) {
            "start" -> {
                soundsEnabled = intent.getBooleanExtra("soundsEnabled", true)
                createChannel()
                startForeground(NOTIFICATION, notification())
                try {
                    configureTimeline(intent)
                    onReady?.invoke()
                    onReady = null
                    onStartError = null
                } catch (error: Exception) {
                    onStartError?.invoke(error.message ?: "Could not start workout audio")
                    onReady = null
                    onStartError = null
                    stopSelf()
                }
            }
            "timeline" -> {
                if (player == null || finishing) { stopSelf(); return START_NOT_STICKY }
                rounds = intent.getIntExtra("rounds", rounds).coerceIn(currentRound, 999)
                roundSeconds = intent.getIntExtra("roundSeconds", roundSeconds).coerceIn(10, 3600)
                val requestedRound = intent.getIntExtra("currentRound", currentRound)
                // Usually an edit affects only future intervals: keep current audio untouched.
                if (requestedRound != currentRound) configureTimeline(intent)
                else refreshCpuLock()
            }
            "options" -> {
                soundsEnabled = intent.getBooleanExtra("soundsEnabled", true)
                val volume = if (soundsEnabled) 1f else 0f
                player?.setVolume(volume, volume)
                if (player == null) stopSelf()
            }
        }
        return START_NOT_STICKY
    }

    private fun configureTimeline(intent: Intent) {
        handler.removeCallbacksAndMessages(null)
        finishing = false
        rounds = intent.getIntExtra("rounds", 20).coerceIn(1, 999)
        currentRound = intent.getIntExtra("currentRound", 1).coerceIn(1, rounds)
        roundSeconds = intent.getIntExtra("roundSeconds", 60).coerceIn(10, 3600)
        currentRoundSeconds = intent.getIntExtra("currentRoundSeconds", roundSeconds).coerceIn(10, 3600)
        val elapsed = intent.getLongExtra("elapsedMilliseconds", 0)
        preparing = elapsed < 10000
        val offset = if (preparing) elapsed else intent.getLongExtra("roundElapsedMilliseconds", 0)
        val seconds = if (preparing) 10 else currentRoundSeconds
        val file = if (preparing) assetFile("countdown.wav") else roundTrack(currentRoundSeconds)
        play(file, offset.toInt())
        segmentEnd = SystemClock.elapsedRealtime() + seconds * 1000L - offset
        refreshCpuLock()
        tick()
    }

    private fun play(file: File, offset: Int = 0, onEnd: (() -> Unit)? = null, segmentStart: Long? = null) {
        playbackGeneration += 1
        val generation = playbackGeneration
        player?.release()
        player = MediaPlayer().apply {
            setAudioAttributes(AudioAttributes.Builder().setUsage(AudioAttributes.USAGE_MEDIA)
                .setContentType(AudioAttributes.CONTENT_TYPE_SONIFICATION).build())
            setWakeMode(applicationContext, PowerManager.PARTIAL_WAKE_LOCK)
            setDataSource(file.absolutePath)
            val volume = if (soundsEnabled) 1f else 0f
            setVolume(volume, volume)
            setOnCompletionListener {
                if (generation == playbackGeneration) onEnd?.invoke()
            }
            prepare()
            val position = if (segmentStart == null) offset.toLong()
                else (SystemClock.elapsedRealtime() - segmentStart).coerceAtLeast(offset.toLong())
            if (position > 0) {
                if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) seekTo(position, MediaPlayer.SEEK_CLOSEST)
                else seekTo(position.toInt())
            }
            start()
        }
    }

    private fun tick() {
        val now = SystemClock.elapsedRealtime()
        var changed = false
        while (now >= segmentEnd) {
            if (preparing) {
                preparing = false
                currentRoundSeconds = roundSeconds
            } else {
                if (currentRound >= rounds) { finish(); return }
                currentRound += 1
                currentRoundSeconds = roundSeconds
            }
            segmentEnd += currentRoundSeconds * 1000L
            changed = true
        }
        if (changed) {
            // Seek past setup/scheduling delay; don't accumulate timing drift.
            play(roundTrack(currentRoundSeconds), segmentStart = segmentEnd - currentRoundSeconds * 1000L)
        }
        (getSystemService(NOTIFICATION_SERVICE) as NotificationManager).notify(NOTIFICATION, notification())
        handler.postDelayed({ tick() }, minOf(1000L, (segmentEnd - SystemClock.elapsedRealtime()).coerceAtLeast(1)))
    }

    private fun finish() {
        if (finishing) return
        finishing = true
        handler.removeCallbacksAndMessages(null)
        onFinished?.invoke()
        play(assetFile("finish.wav"), onEnd = { stopSelf() })
    }

    private fun refreshCpuLock() {
        // Keep the timer alive even during the short gaps between PCM players.
        // The timeout is bounded by the remaining workout; live extensions renew it.
        cpuLock?.let { if (it.isHeld) it.release() }
        val power = getSystemService(POWER_SERVICE) as PowerManager
        cpuLock = power.newWakeLock(PowerManager.PARTIAL_WAKE_LOCK, "EMOM:WorkoutTimeline").apply {
            setReferenceCounted(false)
            val first = (segmentEnd - SystemClock.elapsedRealtime()).coerceAtLeast(0)
            val futureRounds = if (preparing) rounds else (rounds - currentRound).coerceAtLeast(0)
            acquire(first + futureRounds * roundSeconds * 1000L + 5000)
        }
    }

    private fun createChannel() {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            val channel = NotificationChannel(CHANNEL, "EMOM Training", NotificationManager.IMPORTANCE_LOW)
            channel.setSound(null, null)
            (getSystemService(NOTIFICATION_SERVICE) as NotificationManager).createNotificationChannel(channel)
        }
    }

    private fun notification(): Notification {
        val german = Locale.getDefault().language == "de"
        val text = if (preparing) {
            (if (german) "Start in " else "Starting in ") +
                ((segmentEnd - SystemClock.elapsedRealtime()).coerceAtLeast(0) + 999) / 1000 + " s"
        } else (if (german) "Runde " else "Round ") + "$currentRound / $rounds"
        val open = PendingIntent.getActivity(this, 0, Intent(this, MainActivity::class.java),
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE)
        val builder = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) Notification.Builder(this, CHANNEL)
            else Notification.Builder(this)
        return builder.setContentTitle("EMOM").setContentText(text)
            .setSmallIcon(android.R.drawable.ic_lock_idle_alarm).setContentIntent(open)
            .setOngoing(true).setOnlyAlertOnce(true).setCategory(Notification.CATEGORY_SERVICE).build()
    }

    private fun assetFile(name: String): File {
        // Versioned names replace previously cached monotonous sounds on app updates.
        val destination = File(cacheDir, "emom_v2_$name")
        if (!destination.exists()) {
            val path = FlutterInjector.instance().flutterLoader().getLookupKeyForAsset("assets/audio/$name")
            assets.open(path).use { input -> destination.outputStream().use { input.copyTo(it) } }
        }
        return destination
    }

    private fun roundTrack(seconds: Int): File {
        val file = File(cacheDir, "emom_interval_v2_$seconds.wav")
        val length = 44L + seconds * 8000L * 2
        if (file.exists() && file.length() == length) return file
        assetFile("round.wav").copyTo(file, overwrite = true)
        val preCue = assetFile("pre_round.wav").readBytes().drop(44).toByteArray()
        RandomAccessFile(file, "rw").use { output ->
            output.setLength(length)
            fun writeInt(position: Long, value: Int) {
                output.seek(position)
                output.write(ByteBuffer.allocate(4).order(ByteOrder.LITTLE_ENDIAN).putInt(value).array())
            }
            writeInt(4, (length - 8).toInt())
            writeInt(40, (length - 44).toInt())
            for (remaining in 3 downTo 1) {
                output.seek(44L + (seconds - remaining) * 16000L)
                output.write(preCue)
            }
        }
        return file
    }

    override fun onTaskRemoved(rootIntent: Intent?) { stopSelf() }

    override fun onDestroy() {
        handler.removeCallbacksAndMessages(null)
        playbackGeneration += 1
        player?.release()
        player = null
        cpuLock?.let { if (it.isHeld) it.release() }
        cpuLock = null
        onFinished?.invoke()
        stopForeground(STOP_FOREGROUND_REMOVE)
        super.onDestroy()
    }
}
