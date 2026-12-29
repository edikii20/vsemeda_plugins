import Flutter
import UIKit

public class DebugPanelPlugin: NSObject, FlutterPlugin {
  public static func register(with registrar: FlutterPluginRegistrar) {
    let channel = FlutterMethodChannel(
      name: "debug_panel/thermal",
      binaryMessenger: registrar.messenger()
    )
    registrar.addMethodCallDelegate(DebugPanelPlugin(), channel: channel)
  }

  public func handle(_ call: FlutterMethodCall, result: @escaping FlutterResult) {
    switch call.method {
    case "snapshot":
      result(snapshot())
    default:
      result(FlutterMethodNotImplemented)
    }
  }

  private func snapshot() -> [String: Any] {
    let device = UIDevice.current
    if !device.isBatteryMonitoringEnabled {
      device.isBatteryMonitoringEnabled = true
    }
    let process = ProcessInfo.processInfo
    var data: [String: Any] = [
      "platform": "ios",
      "thermalState": thermalState(process.thermalState),
      "lowPowerMode": process.isLowPowerModeEnabled,
      "charging": device.batteryState == .charging || device.batteryState == .full,
      "cpuTimeMs": cpuTimeMs(),
      "uptimeMs": process.systemUptime * 1000,
      "cores": process.activeProcessorCount,
    ]
    if device.batteryLevel >= 0 {
      data["batteryLevel"] = Int((device.batteryLevel * 100).rounded())
    }
    return data
  }

  private func thermalState(_ state: ProcessInfo.ThermalState) -> String {
    switch state {
    case .nominal: return "nominal"
    case .fair: return "fair"
    case .serious: return "serious"
    case .critical: return "critical"
    @unknown default: return "unknown"
    }
  }

  private func cpuTimeMs() -> Double {
    var usage = rusage()
    guard getrusage(RUSAGE_SELF, &usage) == 0 else { return 0 }
    let user = Double(usage.ru_utime.tv_sec) * 1000 + Double(usage.ru_utime.tv_usec) / 1000
    let system = Double(usage.ru_stime.tv_sec) * 1000 + Double(usage.ru_stime.tv_usec) / 1000
    return user + system
  }
}
