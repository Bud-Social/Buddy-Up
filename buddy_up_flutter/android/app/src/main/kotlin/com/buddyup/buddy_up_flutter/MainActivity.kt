package com.buddyup.buddy_up_flutter

import android.app.AlarmManager
import android.app.PictureInPictureParams
import android.content.Intent
import android.content.res.Configuration
import android.os.Build
import androidx.core.content.ContextCompat
import android.os.Bundle
import android.provider.Settings
import android.media.AudioAttributes
import android.media.AudioManager
import android.media.MediaPlayer
import android.net.Uri
import android.util.Rational
import android.view.WindowManager
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
  companion object {
    private const val CHANNEL = "com.buddyup.fit/screen_guard"
    private const val AUDIO_CHANNEL = "com.buddyup.fit/audio"
    private const val EXACT_ALARM_CHANNEL = "com.buddyup.fit/exact_alarm"
    private const val TRACKING_CHANNEL = "com.buddyup.fit/tracking_service"
    private const val SYNC_SERVICE_CHANNEL = "com.buddyup.fit/background_sync_service"
    private const val PIP_CHANNEL = "com.buddyup.fit/pip"
  }
  private val players = mutableMapOf<String, MediaPlayer>()
  private var livePipEnabled = false

  override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
    super.configureFlutterEngine(flutterEngine)
    MethodChannel(flutterEngine.dartExecutor.binaryMessenger, CHANNEL)
      .setMethodCallHandler { call, result ->
        when (call.method) {
          "secure" -> {
            runOnUiThread {
              window.setFlags(
                WindowManager.LayoutParams.FLAG_SECURE,
                WindowManager.LayoutParams.FLAG_SECURE,
              )
            }
            result.success(null)
          }
          "unsecure" -> {
            runOnUiThread { window.clearFlags(WindowManager.LayoutParams.FLAG_SECURE) }
            result.success(null)
          }
          else -> result.notImplemented()
        }
      }
    MethodChannel(flutterEngine.dartExecutor.binaryMessenger, TRACKING_CHANNEL)
      .setMethodCallHandler { call, result ->
        when (call.method) {
          "start" -> {
            val intent = Intent(this, TrackingForegroundService::class.java)
            try {
              if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                ContextCompat.startForegroundService(this, intent)
              } else {
                startService(intent)
              }
              result.success(true)
            } catch (_: Exception) {
              result.success(false)
            }
          }
          "stop" -> {
            stopService(Intent(this, TrackingForegroundService::class.java))
            result.success(null)
          }
          else -> result.notImplemented()
        }
      }
    MethodChannel(flutterEngine.dartExecutor.binaryMessenger, SYNC_SERVICE_CHANNEL)
      .setMethodCallHandler { call, result ->
        when (call.method) {
          "start" -> {
            val intent = Intent(this, BackgroundSyncForegroundService::class.java)
            try {
              if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                ContextCompat.startForegroundService(this, intent)
              } else {
                startService(intent)
              }
              result.success(true)
            } catch (_: Exception) {
              result.success(false)
            }
          }
          "stop" -> {
            stopService(Intent(this, BackgroundSyncForegroundService::class.java))
            result.success(null)
          }
          else -> result.notImplemented()
        }
      }
    MethodChannel(flutterEngine.dartExecutor.binaryMessenger, AUDIO_CHANNEL)
      .setMethodCallHandler { call, result ->
        when (call.method) {
          "playLoop" -> {
            val key = call.argument<String>("key") ?: "ring"
            val asset = call.argument<String>("asset") ?: "assets/ringtones/incoming_ring.wav"
            playAsset(key, asset, call.argument<Boolean>("alarm") == true)
            result.success(null)
          }
          "playFile" -> {
            playFile(call.argument<String>("key") ?: "alarm", call.argument<String>("path") ?: "")
            result.success(null)
          }
          "stop" -> {
            stopAudio(call.argument<String>("key") ?: "ring")
            result.success(null)
          }
          else -> result.notImplemented()
        }
      }
    MethodChannel(flutterEngine.dartExecutor.binaryMessenger, EXACT_ALARM_CHANNEL)
      .setMethodCallHandler { call, result ->
        when (call.method) {
          "openExactAlarmSettings" -> {
            val opened = try {
              val intent = Intent(Settings.ACTION_REQUEST_SCHEDULE_EXACT_ALARM).apply {
                data = Uri.parse("package:$packageName")
              }
              startActivity(intent)
              true
            } catch (_: Exception) {
              false
            }
            result.success(opened)
          }
          "canScheduleExactAlarms" -> {
            val alarmManager = getSystemService(ALARM_SERVICE) as? AlarmManager
            result.success(alarmManager?.canScheduleExactAlarms() ?: true)
          }
          else -> result.notImplemented()
        }
      }
    MethodChannel(flutterEngine.dartExecutor.binaryMessenger, PIP_CHANNEL)
      .setMethodCallHandler { call, result ->
        when (call.method) {
          "setLivePipEnabled" -> {
            livePipEnabled = call.argument<Boolean>("enabled") == true
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
              try {
                setPictureInPictureParams(buildPipParams())
              } catch (_: Exception) {
              }
            }
            result.success(null)
          }
          "enterPip" -> {
            result.success(enterLivePip())
          }
          else -> result.notImplemented()
        }
      }
  }

  private fun attributes(alarm: Boolean): AudioAttributes = AudioAttributes.Builder()
    .setUsage(if (alarm) AudioAttributes.USAGE_ALARM else AudioAttributes.USAGE_VOICE_COMMUNICATION)
    .setContentType(AudioAttributes.CONTENT_TYPE_SONIFICATION)
    .build()

  private fun playAsset(key: String, asset: String, alarm: Boolean) {
    stopAudio(key)
    try {
      val afd = assets.openFd("flutter_assets/$asset")
      val player = MediaPlayer()
      player.setAudioAttributes(attributes(alarm))
      player.setDataSource(afd.fileDescriptor, afd.startOffset, afd.length)
      afd.close()
      player.isLooping = true
      player.setOnPreparedListener { it.start() }
      player.prepareAsync()
      players[key] = player
    } catch (_: Exception) { }
  }

  private fun playFile(key: String, path: String) {
    stopAudio(key)
    if (path.isBlank()) return
    try {
      val player = MediaPlayer()
      player.setAudioAttributes(attributes(true))
      player.setDataSource(path)
      player.isLooping = true
      player.setOnPreparedListener { it.start() }
      player.prepareAsync()
      players[key] = player
    } catch (_: Exception) { }
  }

  private fun stopAudio(key: String) {
    players.remove(key)?.let { try { it.stop() } catch (_: Exception) {}; it.release() }
  }

  private fun buildPipParams(): PictureInPictureParams {
    val builder = PictureInPictureParams.Builder()
      .setAspectRatio(Rational(9, 16))
    if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
      builder.setAutoEnterEnabled(livePipEnabled)
      builder.setSeamlessResizeEnabled(true)
    }
    return builder.build()
  }

  private fun enterLivePip(): Boolean {
    if (!livePipEnabled || Build.VERSION.SDK_INT < Build.VERSION_CODES.O) return false
    return try {
      enterPictureInPictureMode(buildPipParams())
      true
    } catch (_: Exception) {
      false
    }
  }

  override fun onUserLeaveHint() {
    super.onUserLeaveHint()
    // When a live is active, keep it visible over other apps as OS PiP.
    if (livePipEnabled) {
      enterLivePip()
    }
  }

  override fun onPictureInPictureModeChanged(
    isInPictureInPictureMode: Boolean,
    newConfig: Configuration
  ) {
    super.onPictureInPictureModeChanged(isInPictureInPictureMode, newConfig)
  }

  override fun onDestroy() {
    players.keys.toList().forEach { stopAudio(it) }
    super.onDestroy()
  }
}
