package com.zabian.zabian_mobile

import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.content.IntentFilter
import android.os.Build
import android.os.Bundle
import android.view.KeyEvent
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.EventChannel
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {

    private val ZEBRA_CHANNEL      = "com.zabian/zebra"
    private val ZEBRA_SCAN_CHANNEL = "com.zabian/zebra_scans"
    private val SYSTEM_CHANNEL     = "com.zabian/system"
    private val WAKE_WORD_CHANNEL  = "com.zabian/wakeword"
    private val AUDIO_CHANNEL      = "com.zabian/audio"

    private var scanEventSink: EventChannel.EventSink? = null
    private var wakeEventSink: EventChannel.EventSink? = null
    private var pttEventSink: EventChannel.EventSink? = null
    private var barcodeReceiver: BroadcastReceiver? = null
    private var mediaPlayer: android.media.MediaPlayer? = null

    // PTT / trigger keycodes — covers TC53 side button, scan trigger, push-to-talk
    private val PTT_KEYCODES = setOf(
        286,            // KEYCODE_PUSH_TO_TALK
        KeyEvent.KEYCODE_HEADSETHOOK,      // 79 — some PTT headsets
        KeyEvent.KEYCODE_MEDIA_PLAY,       // mapped by some Zebra configs
        103,            // Zebra left trigger (custom)
        104,            // Zebra right trigger (custom)
        KeyEvent.KEYCODE_F12,              // common Zebra scan key remap
    )

    // Intercept PTT / scan trigger → wake ZABIAN without screen unlock
    override fun onKeyDown(keyCode: Int, event: KeyEvent?): Boolean {
        if (keyCode in PTT_KEYCODES) {
            android.util.Log.i("ZABIAN_PTT", "PTT pressed: keyCode=$keyCode")
            wakeEventSink?.success("ptt_pressed")
            com.zabian.app.WakeWordService.wakeSink?.success("ptt_pressed")
            return true
        }
        return super.onKeyDown(keyCode, event)
    }

    override fun onKeyUp(keyCode: Int, event: KeyEvent?): Boolean {
        if (keyCode in PTT_KEYCODES) {
            wakeEventSink?.success("ptt_released")
            return true
        }
        return super.onKeyUp(keyCode, event)
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)

        // ─── Zebra DataWedge Control ─────────────────────────────────────
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, ZEBRA_CHANNEL)
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "isZebraDevice" -> {
                        val isZebra = Build.MANUFACTURER.equals(
                            "Zebra Technologies", ignoreCase = true
                        )
                        result.success(isZebra)
                    }
                    "configureDataWedge" -> {
                        createDataWedgeProfile()
                        result.success("configured")
                    }
                    "triggerScan" -> {
                        val press = call.argument<Boolean>("press") ?: true
                        val state = if (press) "START_SCANNING" else "STOP_SCANNING"
                        sendDataWedgeCommand("com.symbol.datawedge.api.SOFT_SCAN_TRIGGER", state)
                        result.success(true)
                    }
                    else -> result.notImplemented()
                }
            }

        // ─── Barcode Scan Event Stream ───────────────────────────────────
        EventChannel(flutterEngine.dartExecutor.binaryMessenger, ZEBRA_SCAN_CHANNEL)
            .setStreamHandler(object : EventChannel.StreamHandler {
                override fun onListen(args: Any?, sink: EventChannel.EventSink?) {
                    scanEventSink = sink
                    registerBarcodeReceiver()
                }
                override fun onCancel(args: Any?) {
                    unregisterBarcodeReceiver()
                    scanEventSink = null
                }
            })

        // ─── Wake Word Event Stream ──────────────────────────────────────
        EventChannel(flutterEngine.dartExecutor.binaryMessenger, WAKE_WORD_CHANNEL)
            .setStreamHandler(object : EventChannel.StreamHandler {
                override fun onListen(args: Any?, sink: EventChannel.EventSink?) {
                    wakeEventSink = sink
                    // Wire service sink so WakeWordService can send to Flutter
                    com.zabian.app.WakeWordService.wakeSink = sink
                }
                override fun onCancel(args: Any?) {
                    com.zabian.app.WakeWordService.wakeSink = null
                    wakeEventSink = null
                }
            })

        // ─── System Control ──────────────────────────────────────────────
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, SYSTEM_CHANNEL)
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "getBatteryLevel" -> result.success(getBatteryLevel())
                    "getDeviceModel"  -> result.success(Build.MODEL)
                    "isZebraDevice"   -> result.success(
                        Build.MANUFACTURER.equals("Zebra Technologies", ignoreCase = true)
                    )
                    "vibrate" -> {
                        val ms = call.argument<Int>("duration") ?: 50
                        @Suppress("DEPRECATION")
                        (getSystemService(Context.VIBRATOR_SERVICE) as android.os.Vibrator)
                            .vibrate(ms.toLong())
                        result.success(true)
                    }
                    "keepScreenOn" -> {
                        val keep = call.argument<Boolean>("keep") ?: true
                        if (keep) window.addFlags(
                            android.view.WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON
                        ) else window.clearFlags(
                            android.view.WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON
                        )
                        result.success(true)
                    }
                    "startWakeWord" -> {
                        startWakeWordService()
                        result.success(true)
                    }
                    "stopWakeWord" -> {
                        stopWakeWordService()
                        result.success(true)
                    }
                    else -> result.notImplemented()
                }
            }

        // ─── Audio Playback (for TTS audio bytes) ────────────────────────
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, AUDIO_CHANNEL)
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "playBytes" -> {
                        val data = call.argument<ByteArray>("data")
                        if (data != null) {
                            playAudioBytes(data)
                            result.success(true)
                        } else {
                            result.error("NO_DATA", "No audio bytes provided", null)
                        }
                    }
                    else -> result.notImplemented()
                }
            }
    }

    // ─── Wake Word Service ───────────────────────────────────────────────────

    private fun startWakeWordService() {
        val intent = Intent(this, com.zabian.app.WakeWordService::class.java).apply {
            action = com.zabian.app.WakeWordService.ACTION_START
        }
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            startForegroundService(intent)
        } else {
            startService(intent)
        }
    }

    private fun stopWakeWordService() {
        val intent = Intent(this, com.zabian.app.WakeWordService::class.java).apply {
            action = com.zabian.app.WakeWordService.ACTION_STOP
        }
        startService(intent)
    }

    // ─── DataWedge Setup ─────────────────────────────────────────────────────

    private fun createDataWedgeProfile() {
        val barcodeConfig = Bundle().apply {
            putString("PLUGIN_NAME", "BARCODE")
            putString("RESET_CONFIG", "true")
            val params = Bundle().apply {
                putString("scanner_selection", "auto")
                putString("scanner_input_enabled", "true")
            }
            putBundle("PARAM_LIST", params)
        }
        val intentConfig = Bundle().apply {
            putString("PLUGIN_NAME", "INTENT")
            putString("RESET_CONFIG", "true")
            val params = Bundle().apply {
                putString("intent_output_enabled", "true")
                putString("intent_action", "com.zabian.ACTION_BARCODE_DATA")
                putString("intent_delivery", "2")
            }
            putBundle("PARAM_LIST", params)
        }
        val profileConfig = Bundle().apply {
            putString("PROFILE_NAME", "ZABIAN")
            putString("PROFILE_ENABLED", "true")
            putString("CONFIG_MODE", "CREATE_IF_NOT_EXIST")
            val appList = Bundle().apply {
                putString("PACKAGE_NAME", packageName)
                putStringArray("ACTIVITY_LIST", arrayOf("*"))
            }
            putParcelableArray("APP_LIST", arrayOf(appList))
            putParcelableArray("PLUGIN_CONFIG", arrayOf(barcodeConfig, intentConfig))
        }
        sendBroadcast(Intent("com.symbol.datawedge.api.ACTION").apply {
            putExtra("com.symbol.datawedge.api.SET_CONFIG", profileConfig)
        })
    }

    private fun sendDataWedgeCommand(action: String, value: String) {
        sendBroadcast(Intent("com.symbol.datawedge.api.ACTION").apply {
            putExtra(action, value)
        })
    }

    private fun registerBarcodeReceiver() {
        barcodeReceiver = object : BroadcastReceiver() {
            override fun onReceive(context: Context?, intent: Intent?) {
                val barcode = intent?.getStringExtra("com.symbol.datawedge.data_string") ?: return
                val type = intent.getStringExtra("com.symbol.datawedge.label_type") ?: "UNKNOWN"
                scanEventSink?.success(mapOf("barcode" to barcode, "type" to type))
            }
        }
        registerReceiver(barcodeReceiver, IntentFilter("com.zabian.ACTION_BARCODE_DATA"))
    }

    private fun unregisterBarcodeReceiver() {
        barcodeReceiver?.let { try { unregisterReceiver(it) } catch (_: Exception) {} }
        barcodeReceiver = null
    }

    // ─── Audio ───────────────────────────────────────────────────────────────

    private fun playAudioBytes(data: ByteArray) {
        try {
            mediaPlayer?.release()
            val tempFile = java.io.File(cacheDir, "zabian_audio.mp3")
            tempFile.writeBytes(data)
            mediaPlayer = android.media.MediaPlayer().apply {
                setDataSource(tempFile.absolutePath)
                prepare()
                start()
            }
        } catch (e: Exception) {
            android.util.Log.e("ZABIAN_AUDIO", "Playback error: $e")
        }
    }

    // ─── Battery ─────────────────────────────────────────────────────────────

    private fun getBatteryLevel(): Int {
        val bm = getSystemService(Context.BATTERY_SERVICE) as android.os.BatteryManager
        return bm.getIntProperty(android.os.BatteryManager.BATTERY_PROPERTY_CAPACITY)
    }

    override fun onDestroy() {
        unregisterBarcodeReceiver()
        stopWakeWordService()
        mediaPlayer?.release()
        super.onDestroy()
    }
}
