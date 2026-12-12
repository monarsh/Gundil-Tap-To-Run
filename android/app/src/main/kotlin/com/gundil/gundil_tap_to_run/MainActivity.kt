package com.gundil.gundil_tap_to_run

import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.content.IntentFilter
import android.os.BatteryManager
import android.os.PowerManager
import android.view.WindowManager
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.EventChannel
import io.flutter.plugin.common.MethodChannel

/**
 * Power channel for the app:
 * - "gundil/power" methods: getState, setBrightness(value), setKeepScreenOn(on).
 * - "gundil/power/events": sends {charging, powerSave} when they change.
 * No extra plugin, so it works on Android 7 (API 24) and up.
 */
class MainActivity : FlutterActivity() {
    private var receiver: BroadcastReceiver? = null

    private fun powerState(): Map<String, Boolean> {
        val battery = registerReceiver(null, IntentFilter(Intent.ACTION_BATTERY_CHANGED))
        val plugged = battery?.getIntExtra(BatteryManager.EXTRA_PLUGGED, 0) ?: 0
        val pm = getSystemService(Context.POWER_SERVICE) as PowerManager
        return mapOf("charging" to (plugged != 0), "powerSave" to pm.isPowerSaveMode)
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        val messenger = flutterEngine.dartExecutor.binaryMessenger

        MethodChannel(messenger, "gundil/power").setMethodCallHandler { call, result ->
            when (call.method) {
                "getState" -> result.success(powerState())
                "setBrightness" -> {
                    // Value 0..1 sets the app brightness. A negative value gives control back to the system.
                    val value = (call.argument<Double>("value") ?: -1.0).toFloat()
                    val attrs = window.attributes
                    attrs.screenBrightness =
                        if (value < 0f) WindowManager.LayoutParams.BRIGHTNESS_OVERRIDE_NONE else value.coerceIn(0.01f, 1f)
                    window.attributes = attrs
                    result.success(null)
                }
                "setKeepScreenOn" -> {
                    if (call.argument<Boolean>("on") == true) {
                        window.addFlags(WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON)
                    } else {
                        window.clearFlags(WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON)
                    }
                    result.success(null)
                }
                else -> result.notImplemented()
            }
        }

        EventChannel(messenger, "gundil/power/events").setStreamHandler(object : EventChannel.StreamHandler {
            override fun onListen(arguments: Any?, events: EventChannel.EventSink) {
                val r = object : BroadcastReceiver() {
                    override fun onReceive(context: Context, intent: Intent) {
                        events.success(powerState())
                    }
                }
                val filter = IntentFilter().apply {
                    addAction(Intent.ACTION_POWER_CONNECTED)
                    addAction(Intent.ACTION_POWER_DISCONNECTED)
                    addAction(PowerManager.ACTION_POWER_SAVE_MODE_CHANGED)
                }
                registerReceiver(r, filter)
                receiver = r
                events.success(powerState())
            }

            override fun onCancel(arguments: Any?) {
                receiver?.let { unregisterReceiver(it) }
                receiver = null
            }
        })
    }

    override fun onDestroy() {
        receiver?.let { unregisterReceiver(it) }
        receiver = null
        super.onDestroy()
    }
}
