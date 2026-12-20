package com.muciriz.alarm_controller

import android.content.Context
import android.media.AudioAttributes
import android.media.AudioFocusRequest
import android.media.AudioManager
import android.media.MediaPlayer
import android.media.RingtoneManager
import android.os.Build
import android.os.VibrationEffect
import android.os.Vibrator
import android.os.VibratorManager
import io.flutter.embedding.engine.plugins.FlutterPlugin
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import io.flutter.plugin.common.MethodChannel.MethodCallHandler
import io.flutter.plugin.common.MethodChannel.Result

/**
 * Native Alarm Controller Plugin
 * Ensures static single-instance MediaPlayer and Vibrator that can be started
 * or stopped across both background FCM isolate and foreground UI activities.
 */
class AlarmControllerPlugin : FlutterPlugin, MethodCallHandler {
    private var channel: MethodChannel? = null
    private var context: Context? = null

    companion object {
        const val CHANNEL_NAME = "com.muciriz.staff/alarm"
        private var mediaPlayer: MediaPlayer? = null
        private var vibrator: Vibrator? = null
        private var timeoutHandler: android.os.Handler? = null
        private var timeoutRunnable: Runnable? = null

        @Synchronized
        fun isPlayingInternal(): Boolean {
            val isAudioPlaying = try {
                mediaPlayer?.isPlaying == true
            } catch (_: Exception) {
                false
            }
            return isAudioPlaying || (vibrator != null)
        }

        @Synchronized
        fun playAlarmInternal(ctx: Context) {
            // First stop any currently playing alarm
            stopAlarmInternal(ctx)

            try {
                val alarmUri = RingtoneManager.getDefaultUri(RingtoneManager.TYPE_ALARM)
                    ?: RingtoneManager.getDefaultUri(RingtoneManager.TYPE_NOTIFICATION)
                    ?: RingtoneManager.getDefaultUri(RingtoneManager.TYPE_RINGTONE)

                mediaPlayer = MediaPlayer().apply {
                    setDataSource(ctx.applicationContext, alarmUri)
                    setAudioAttributes(
                        AudioAttributes.Builder()
                            .setUsage(AudioAttributes.USAGE_ALARM)
                            .setContentType(AudioAttributes.CONTENT_TYPE_SONIFICATION)
                            .build()
                    )
                    isLooping = true
                    prepare()
                    start()
                }
            } catch (e: Exception) {
                e.printStackTrace()
            }

            try {
                val v = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
                    val vm = ctx.getSystemService(Context.VIBRATOR_MANAGER_SERVICE) as? VibratorManager
                    vm?.defaultVibrator
                } else {
                    @Suppress("DEPRECATION")
                    ctx.getSystemService(Context.VIBRATOR_SERVICE) as? Vibrator
                }

                v?.let {
                    vibrator = it
                    val timings = longArrayOf(0, 1000, 500, 1000, 500, 1000)
                    if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                        it.vibrate(VibrationEffect.createWaveform(timings, 0))
                    } else {
                        @Suppress("DEPRECATION")
                        it.vibrate(timings, 0)
                    }
                }
            } catch (e: Exception) {
                e.printStackTrace()
            }

            // Auto-timeout after 60 seconds of continuous ringing
            try {
                timeoutHandler = android.os.Handler(android.os.Looper.getMainLooper())
                timeoutRunnable = Runnable {
                    stopAlarmInternal(ctx)
                }
                timeoutHandler?.postDelayed(timeoutRunnable!!, 60000L)
            } catch (e: Exception) {
                e.printStackTrace()
            }
        }

        @Synchronized
        fun stopAlarmInternal(ctx: Context?) {
            try {
                timeoutRunnable?.let { timeoutHandler?.removeCallbacks(it) }
            } catch (_: Exception) {}
            timeoutRunnable = null
            timeoutHandler = null

            mediaPlayer?.let { player ->
                try {
                    if (player.isPlaying) {
                        player.stop()
                    }
                } catch (_: Exception) {}
                try {
                    player.reset()
                } catch (_: Exception) {}
                try {
                    player.release()
                } catch (_: Exception) {}
            }
            mediaPlayer = null

            try {
                vibrator?.cancel()
            } catch (e: Exception) {
                e.printStackTrace()
            } finally {
                vibrator = null
            }

            // Interrupt any system ringtones that might be playing in mediaserver
            try {
                val audioManager = ctx?.getSystemService(Context.AUDIO_SERVICE) as? AudioManager
                if (audioManager != null) {
                    if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                        val focusRequest = AudioFocusRequest.Builder(AudioManager.AUDIOFOCUS_GAIN_TRANSIENT)
                            .build()
                        audioManager.requestAudioFocus(focusRequest)
                        audioManager.abandonAudioFocusRequest(focusRequest)
                    } else {
                        @Suppress("DEPRECATION")
                        audioManager.requestAudioFocus(null, AudioManager.STREAM_ALARM, AudioManager.AUDIOFOCUS_GAIN_TRANSIENT)
                        @Suppress("DEPRECATION")
                        audioManager.abandonAudioFocus(null)
                    }
                }
            } catch (e: Exception) {
                e.printStackTrace()
            }
        }
    }

    override fun onAttachedToEngine(flutterPluginBinding: FlutterPlugin.FlutterPluginBinding) {
        context = flutterPluginBinding.applicationContext
        channel = MethodChannel(flutterPluginBinding.binaryMessenger, CHANNEL_NAME)
        channel?.setMethodCallHandler(this)
    }

    override fun onMethodCall(call: MethodCall, result: Result) {
        val ctx = context ?: return result.error("NO_CONTEXT", "Application context is null", null)
        when (call.method) {
            "playAlarm", "play" -> {
                playAlarmInternal(ctx)
                result.success(true)
            }
            "stopAlarm", "stop" -> {
                stopAlarmInternal(ctx)
                result.success(true)
            }
            "isPlaying" -> {
                result.success(isPlayingInternal())
            }
            else -> result.notImplemented()
        }
    }

    override fun onDetachedFromEngine(binding: FlutterPlugin.FlutterPluginBinding) {
        channel?.setMethodCallHandler(null)
        channel = null
        context = null
    }
}
