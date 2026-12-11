package com.healthtagram.healthtagram

import android.content.Context
import android.media.AudioAttributes
import android.media.AudioFormat
import android.media.AudioTrack
import android.os.Handler
import android.os.Looper
import android.os.PowerManager
import com.ryanheise.audioservice.AudioServiceActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

/**
 * 미디어 세션(audio_service)을 쓰기 위해 AudioServiceActivity 를 상속한다.
 *
 * 운동 중에는
 *  - CPU 웨이크락(PARTIAL): 화면이 꺼져도 카운트 타이머가 멈추지 않게
 *  - 무음 오디오 트랙(USAGE_MEDIA, 반복): 안드로이드는 "최근에 미디어를 재생 중인 앱"에
 *    이어폰 버튼을 보내는데, 짧은 음성 클립만으로는 재생 중인 앱으로 잡히지 않는다.
 *    오디오 포커스를 요청하지 않으므로 듣던 음악은 끊기지 않는다.
 *  - 음악 앱은 곡이 바뀔 때마다 재생을 새로 시작해 버튼을 가져가므로,
 *    운동 중에는 몇 초마다 무음 트랙을 다시 재생해 이어폰 버튼을 코치 쪽으로 되찾는다.
 */
class MainActivity : AudioServiceActivity() {
    private var cpuLock: PowerManager.WakeLock? = null
    private var silence: AudioTrack? = null
    private val handler = Handler(Looper.getMainLooper())

    /** 운동 중 주기적으로 버튼 제어권 되찾기 */
    private val reclaimLoop = object : Runnable {
        override fun run() {
            val t = silence ?: return
            try {
                // 잠깐 멈췄다 다시 재생하면 안드로이드가 '새로 재생을 시작한 앱'으로 본다
                t.pause()
                handler.postDelayed({
                    try {
                        silence?.play()
                    } catch (_: Exception) {
                    }
                }, RESUME_GAP_MS)
            } catch (_: Exception) {
            }
            handler.postDelayed(this, RECLAIM_EVERY_MS)
        }
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        // 홈 화면 위젯 갱신
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "healthtagram/widget")
            .setMethodCallHandler { call, result ->
                if (call.method == "update") {
                    WeekWidget.refresh(this)
                    result.success(true)
                } else {
                    result.notImplemented()
                }
            }
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "healthtagram/cpu_lock")
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "acquire" -> {
                        acquireCpu()
                        startSilence()
                        result.success(true)
                    }
                    // 세트 시작 때마다 다시 재생해 이어폰 버튼을 코치 쪽으로 되찾는다
                    "reclaim" -> {
                        restartSilence()
                        result.success(true)
                    }
                    "release" -> {
                        releaseAll()
                        result.success(true)
                    }
                    else -> result.notImplemented()
                }
            }
    }

    private fun acquireCpu() {
        if (cpuLock?.isHeld == true) return
        val pm = getSystemService(Context.POWER_SERVICE) as PowerManager
        // 운동 1회 최대 4시간 후 자동 해제 (해제 누락 대비)
        cpuLock = pm.newWakeLock(PowerManager.PARTIAL_WAKE_LOCK, "healthtagram:coach")
            .apply { acquire(4 * 60 * 60 * 1000L) }
    }

    private fun startSilence() {
        if (silence != null) return
        try {
            val rate = 8000
            val samples = ShortArray(rate) // 1초 무음
            val track = AudioTrack.Builder()
                .setAudioAttributes(
                    AudioAttributes.Builder()
                        .setUsage(AudioAttributes.USAGE_MEDIA)
                        .setContentType(AudioAttributes.CONTENT_TYPE_MUSIC)
                        .build()
                )
                .setAudioFormat(
                    AudioFormat.Builder()
                        .setEncoding(AudioFormat.ENCODING_PCM_16BIT)
                        .setSampleRate(rate)
                        .setChannelMask(AudioFormat.CHANNEL_OUT_MONO)
                        .build()
                )
                .setTransferMode(AudioTrack.MODE_STATIC)
                .setBufferSizeInBytes(samples.size * 2)
                .build()
            track.write(samples, 0, samples.size)
            track.setLoopPoints(0, samples.size, -1)
            track.play()
            silence = track
            handler.removeCallbacks(reclaimLoop)
            handler.postDelayed(reclaimLoop, RECLAIM_EVERY_MS)
        } catch (e: Exception) {
            silence = null
        }
    }

    private fun restartSilence() {
        stopSilence()
        startSilence()
    }

    private fun stopSilence() {
        handler.removeCallbacks(reclaimLoop)
        silence?.let {
            try {
                it.stop()
            } catch (_: Exception) {
            }
            it.release()
        }
        silence = null
    }

    private fun releaseAll() {
        stopSilence()
        cpuLock?.let { if (it.isHeld) it.release() }
        cpuLock = null
    }

    override fun onDestroy() {
        releaseAll()
        super.onDestroy()
    }

    companion object {
        private const val RECLAIM_EVERY_MS = 4000L
        private const val RESUME_GAP_MS = 120L
    }
}
