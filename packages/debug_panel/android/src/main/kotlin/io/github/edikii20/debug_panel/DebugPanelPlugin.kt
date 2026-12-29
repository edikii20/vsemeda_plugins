package io.github.edikii20.debug_panel

import android.content.Context
import android.content.Intent
import android.content.IntentFilter
import android.os.BatteryManager
import android.os.Build
import android.os.PowerManager
import android.os.Process
import android.os.SystemClock
import io.flutter.embedding.engine.plugins.FlutterPlugin
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel

class DebugPanelPlugin : FlutterPlugin, MethodChannel.MethodCallHandler {
  private lateinit var channel: MethodChannel
  private lateinit var context: Context

  override fun onAttachedToEngine(binding: FlutterPlugin.FlutterPluginBinding) {
    context = binding.applicationContext
    channel = MethodChannel(binding.binaryMessenger, "debug_panel/thermal")
    channel.setMethodCallHandler(this)
  }

  override fun onDetachedFromEngine(binding: FlutterPlugin.FlutterPluginBinding) {
    channel.setMethodCallHandler(null)
  }

  override fun onMethodCall(call: MethodCall, result: MethodChannel.Result) {
    when (call.method) {
      "snapshot" -> result.success(snapshot())
      else -> result.notImplemented()
    }
  }

  private fun snapshot(): Map<String, Any?> {
    val power = context.getSystemService(Context.POWER_SERVICE) as PowerManager
    val battery = context.registerReceiver(null, IntentFilter(Intent.ACTION_BATTERY_CHANGED))
    val temperature = battery?.getIntExtra(BatteryManager.EXTRA_TEMPERATURE, Int.MIN_VALUE)
      ?.takeIf { it != Int.MIN_VALUE }
    val level = battery?.getIntExtra(BatteryManager.EXTRA_LEVEL, -1) ?: -1
    val scale = battery?.getIntExtra(BatteryManager.EXTRA_SCALE, -1) ?: -1
    val plugged = battery?.getIntExtra(BatteryManager.EXTRA_PLUGGED, 0) ?: 0
    val status = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
      power.currentThermalStatus
    } else {
      null
    }
    val headroom = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.R) {
      power.getThermalHeadroom(10).takeUnless { it.isNaN() }?.toDouble()
    } else {
      null
    }
    return mapOf(
      "platform" to "android",
      "thermalStatus" to status,
      "headroom" to headroom,
      "batteryTemperature" to temperature?.let { it / 10.0 },
      "batteryLevel" to if (level >= 0 && scale > 0) level * 100 / scale else null,
      "charging" to (plugged != 0),
      "lowPowerMode" to power.isPowerSaveMode,
      "cpuTimeMs" to Process.getElapsedCpuTime().toDouble(),
      "uptimeMs" to SystemClock.elapsedRealtime().toDouble(),
      "cores" to Runtime.getRuntime().availableProcessors(),
    )
  }
}
