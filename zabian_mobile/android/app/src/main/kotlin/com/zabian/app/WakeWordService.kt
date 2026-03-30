package com.zabian.app

import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.app.Service
import android.content.Intent
import android.os.Build
import android.os.IBinder
import android.speech.RecognitionListener
import android.speech.RecognizerIntent
import android.speech.SpeechRecognizer
import android.util.Log
import androidx.core.app.NotificationCompat
import io.flutter.plugin.common.EventChannel
import io.flutter.plugin.common.MethodChannel
import java.util.Locale

/**
 * WakeWordService — runs in the foreground, always listening for "Zabian".
 * When detected, sends an event to Flutter via EventChannel to trigger full
 * listening mode (or the orb activation animation).
 */
class WakeWordService : Service() {

    companion object {
        const val TAG = "WakeWordService"
        const val CHANNEL_ID = "zabian_wakeword"
        const val NOTIF_ID = 9001
        const val ACTION_START = "com.zabian.WAKE_START"
        const val ACTION_STOP  = "com.zabian.WAKE_STOP"

        // Say "bro" OR "zabian" — both wake me up
        val WAKE_WORDS = listOf("bro", "zabian", "hey bro", "yo bro", "oi bro")

        @Volatile var wakeSink: EventChannel.EventSink? = null
    }

    private var speechRecognizer: SpeechRecognizer? = null
    private var isListening = false
    private var enabled = false

    // ── Lifecycle ─────────────────────────────────────────────────────────────

    override fun onCreate() {
        super.onCreate()
        createNotificationChannel()
    }

    override fun onStartCommand(intent: Intent?, flags: Int, startId: Int): Int {
        when (intent?.action) {
            ACTION_START -> {
                enabled = true
                startForegroundNotification()
                startListeningCycle()
                Log.i(TAG, "Wake word service started.")
            }
            ACTION_STOP -> {
                stopSelf()
            }
        }
        return START_STICKY
    }

    override fun onBind(intent: Intent?): IBinder? = null

    override fun onDestroy() {
        enabled = false
        speechRecognizer?.destroy()
        speechRecognizer = null
        Log.i(TAG, "Wake word service destroyed.")
        super.onDestroy()
    }

    // ── Recognition cycle ─────────────────────────────────────────────────────

    private fun startListeningCycle() {
        if (!enabled || !SpeechRecognizer.isRecognitionAvailable(this)) return

        speechRecognizer?.destroy()
        speechRecognizer = SpeechRecognizer.createSpeechRecognizer(this)
        speechRecognizer?.setRecognitionListener(object : RecognitionListener {

            override fun onReadyForSpeech(params: android.os.Bundle?) {
                isListening = true
            }

            override fun onResults(results: android.os.Bundle?) {
                isListening = false
                val matches = results?.getStringArrayList(SpeechRecognizer.RESULTS_RECOGNITION)
                val heard = matches?.firstOrNull()?.lowercase(Locale.getDefault()) ?: ""
                Log.d(TAG, "Heard: $heard")
                if (WAKE_WORDS.any { it in heard }) {
                    Log.i(TAG, "Wake word detected: $heard")
                    notifyFlutter()
                }
                if (enabled) startListeningCycle()
            }

            override fun onPartialResults(partial: android.os.Bundle?) {
                val matches = partial?.getStringArrayList(SpeechRecognizer.RESULTS_RECOGNITION)
                val heard = matches?.firstOrNull()?.lowercase(Locale.getDefault()) ?: ""
                if (WAKE_WORDS.any { it in heard }) {
                    Log.i(TAG, "Wake word detected (partial): $heard")
                    notifyFlutter()
                }
            }

            override fun onError(error: Int) {
                isListening = false
                Log.w(TAG, "STT error: $error")
                if (enabled) {
                    android.os.Handler(mainLooper).postDelayed({
                        if (enabled) startListeningCycle()
                    }, 1500)
                }
            }

            override fun onBeginningOfSpeech() {}
            override fun onBufferReceived(buffer: ByteArray?) {}
            override fun onEndOfSpeech() {}
            override fun onEvent(eventType: Int, params: android.os.Bundle?) {}
            override fun onRmsChanged(rmsdB: Float) {}
        })

        val intent = Intent(RecognizerIntent.ACTION_RECOGNIZE_SPEECH).apply {
            putExtra(RecognizerIntent.EXTRA_LANGUAGE_MODEL, RecognizerIntent.LANGUAGE_MODEL_FREE_FORM)
            putExtra(RecognizerIntent.EXTRA_LANGUAGE, "en-US")
            putExtra(RecognizerIntent.EXTRA_PARTIAL_RESULTS, true)
            putExtra(RecognizerIntent.EXTRA_MAX_RESULTS, 1)
            putExtra(RecognizerIntent.EXTRA_SPEECH_INPUT_COMPLETE_SILENCE_LENGTH_MILLIS, 1500L)
        }
        speechRecognizer?.startListening(intent)
    }

    private fun notifyFlutter() {
        try {
            wakeSink?.success("wake")
        } catch (e: Exception) {
            Log.e(TAG, "Failed to notify Flutter: $e")
        }
    }

    // ── Foreground notification ───────────────────────────────────────────────

    private fun createNotificationChannel() {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            val channel = NotificationChannel(
                CHANNEL_ID,
                "Zabian Wake Word",
                NotificationManager.IMPORTANCE_LOW
            ).apply {
                description = "Listening for 'Zabian' wake word"
                setShowBadge(false)
            }
            getSystemService(NotificationManager::class.java)?.createNotificationChannel(channel)
        }
    }

    private fun startForegroundNotification() {
        val openIntent = PendingIntent.getActivity(
            this, 0,
            packageManager.getLaunchIntentForPackage(packageName),
            PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_UPDATE_CURRENT
        )
        val notification = NotificationCompat.Builder(this, CHANNEL_ID)
            .setContentTitle("ZABIAN")
            .setContentText("Listening for wake word...")
            .setSmallIcon(android.R.drawable.ic_btn_speak_now)
            .setOngoing(true)
            .setContentIntent(openIntent)
            .setPriority(NotificationCompat.PRIORITY_LOW)
            .build()
        startForeground(NOTIF_ID, notification)
    }
}
