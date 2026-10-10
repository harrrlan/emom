package com.harlan.emom

import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import android.content.Intent
import android.os.Build
import android.view.WindowManager

class MainActivity : FlutterActivity() {
    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        WorkoutAudioService.onFinished = {
            runOnUiThread { window.clearFlags(WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON) }
        }
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "com.harlan.emom/workout")
            .setMethodCallHandler { call, result ->
                try {
                    when (call.method) {
                        "start" -> {
                            val intent = Intent(this, WorkoutAudioService::class.java)
                                .setAction("start")
                                .putExtra("rounds", call.argument<Int>("rounds") ?: 20)
                                .putExtra("roundSeconds", call.argument<Int>("roundSeconds") ?: 60)
                                .putExtra("elapsedMilliseconds", (call.argument<Number>("elapsedMilliseconds") ?: 0).toLong())
                                .putExtra("currentRound", call.argument<Int>("currentRound") ?: 1)
                                .putExtra("currentRoundSeconds", call.argument<Int>("currentRoundSeconds") ?: 60)
                                .putExtra("roundElapsedMilliseconds", (call.argument<Number>("roundElapsedMilliseconds") ?: 0).toLong())
                                .putExtra("soundsEnabled", call.argument<Boolean>("soundsEnabled") ?: true)
                            WorkoutAudioService.onReady = {
                                setScreenOn(call.argument<Boolean>("keepScreenOn") ?: true)
                                result.success(null)
                            }
                            WorkoutAudioService.onStartError = { message ->
                                setScreenOn(false)
                                result.error("workout_audio", message, null)
                            }
                            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) startForegroundService(intent)
                            else startService(intent)
                        }
                        "timeline" -> {
                            startService(Intent(this, WorkoutAudioService::class.java).setAction("timeline")
                                .putExtra("rounds", call.argument<Int>("rounds") ?: 20)
                                .putExtra("roundSeconds", call.argument<Int>("roundSeconds") ?: 60)
                                .putExtra("currentRound", call.argument<Int>("currentRound") ?: 1)
                                .putExtra("currentRoundSeconds", call.argument<Int>("currentRoundSeconds") ?: 60)
                                .putExtra("elapsedMilliseconds", (call.argument<Number>("elapsedMilliseconds") ?: 0).toLong())
                                .putExtra("roundElapsedMilliseconds", (call.argument<Number>("roundElapsedMilliseconds") ?: 0).toLong()))
                            result.success(null)
                        }
                        "options" -> {
                            startService(Intent(this, WorkoutAudioService::class.java).setAction("options")
                                .putExtra("soundsEnabled", call.argument<Boolean>("soundsEnabled") ?: true))
                            setScreenOn(call.argument<Boolean>("keepScreenOn") ?: true)
                            result.success(null)
                        }
                        "complete" -> {
                            setScreenOn(false)
                            // The service completes independently when Flutter is suspended.
                            result.success(null)
                        }
                        "stop" -> {
                            stopService(Intent(this, WorkoutAudioService::class.java))
                            setScreenOn(false)
                            result.success(null)
                        }
                        else -> result.notImplemented()
                    }
                } catch (error: Exception) {
                    setScreenOn(false)
                    result.error("workout_audio", error.message, null)
                }
            }
    }

    private fun setScreenOn(enabled: Boolean) {
        if (enabled) window.addFlags(WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON)
        else window.clearFlags(WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON)
    }

    override fun onDestroy() {
        WorkoutAudioService.onFinished = null
        WorkoutAudioService.onReady = null
        WorkoutAudioService.onStartError = null
        super.onDestroy()
    }
}
