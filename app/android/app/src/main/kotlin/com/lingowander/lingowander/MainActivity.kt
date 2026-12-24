package com.lingowander.lingowander

import android.media.AudioAttributes
import android.media.AudioFocusRequest
import android.media.AudioManager
import android.media.MediaPlayer
import android.os.Build
import android.os.Bundle
import android.view.View
import android.view.WindowInsets
import android.view.WindowInsetsController
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.File

/// Landscape cafe shell. Playback is a local wav. This activity does not
/// record and does not request a microphone.
class MainActivity : FlutterActivity() {
    private var player: MediaPlayer? = null
    private var focusRequest: AudioFocusRequest? = null

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        hideSystemBars()
    }

    override fun onWindowFocusChanged(hasFocus: Boolean) {
        super.onWindowFocusChanged(hasFocus)
        if (hasFocus) hideSystemBars()
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            "com.lingowander/cafe_audio",
        ).setMethodCallHandler { call, result ->
            when (call.method) {
                "playWav" -> {
                    val bytes = call.arguments as? ByteArray
                    if (bytes == null || bytes.isEmpty()) {
                        result.error("empty", "没有音频数据", null)
                        return@setMethodCallHandler
                    }
                    try {
                        playWav(bytes)
                        result.success(null)
                    } catch (error: Exception) {
                        result.error("play", error.message, null)
                    }
                }
                else -> result.notImplemented()
            }
        }
    }

    override fun onDestroy() {
        player?.release()
        player = null
        abandonFocus()
        super.onDestroy()
    }

    private fun playWav(bytes: ByteArray) {
        val file = File(cacheDir, "cafe_advance.wav")
        file.writeBytes(bytes)
        val next = MediaPlayer()
        try {
            next.setAudioAttributes(playbackAttributes)
            next.setDataSource(file.absolutePath)
            next.setVolume(1f, 1f)
            next.setOnCompletionListener { finished ->
                finished.release()
                if (player === finished) player = null
                abandonFocus()
            }
            next.setOnErrorListener { failed, _, _ ->
                failed.release()
                if (player === failed) player = null
                abandonFocus()
                true
            }
            next.prepare()
            requestFocus()
            player?.release()
            player = next
            next.start()
        } catch (error: Exception) {
            next.release()
            if (player === next) player = null
            throw error
        }
    }

    private fun requestFocus() {
        val manager = getSystemService(AudioManager::class.java) ?: return
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.O) return
        val request = AudioFocusRequest.Builder(AudioManager.AUDIOFOCUS_GAIN_TRANSIENT_MAY_DUCK)
            .setAudioAttributes(playbackAttributes)
            .build()
        focusRequest = request
        manager.requestAudioFocus(request)
    }

    private fun abandonFocus() {
        val request = focusRequest ?: return
        focusRequest = null
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.O) return
        getSystemService(AudioManager::class.java)?.abandonAudioFocusRequest(request)
    }

    private fun hideSystemBars() {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.R) {
            window.insetsController?.let { controller ->
                controller.systemBarsBehavior =
                    WindowInsetsController.BEHAVIOR_SHOW_TRANSIENT_BARS_BY_SWIPE
                controller.hide(WindowInsets.Type.systemBars())
            }
            return
        }
        @Suppress("DEPRECATION")
        window.decorView.systemUiVisibility =
            View.SYSTEM_UI_FLAG_IMMERSIVE_STICKY or
                View.SYSTEM_UI_FLAG_LAYOUT_STABLE or
                View.SYSTEM_UI_FLAG_LAYOUT_HIDE_NAVIGATION or
                View.SYSTEM_UI_FLAG_LAYOUT_FULLSCREEN or
                View.SYSTEM_UI_FLAG_HIDE_NAVIGATION or
                View.SYSTEM_UI_FLAG_FULLSCREEN
    }

    private companion object {
        val playbackAttributes: AudioAttributes = AudioAttributes.Builder()
            .setUsage(AudioAttributes.USAGE_MEDIA)
            .setContentType(AudioAttributes.CONTENT_TYPE_MUSIC)
            .build()
    }
}
