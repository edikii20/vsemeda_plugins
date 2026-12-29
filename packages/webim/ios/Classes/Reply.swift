import Flutter

/// Отвечает во Flutter ровно один раз и только из главного потока.
final class Reply {
    private var result: FlutterResult?

    init(_ result: @escaping FlutterResult) {
        self.result = result
    }

    func success(_ value: Any? = nil) {
        send(value)
    }

    func error(_ code: String, _ message: String?) {
        send(FlutterError(code: code, message: message, details: nil))
    }

    private func send(_ value: Any?) {
        onMainThread {
            self.result?(value)
            self.result = nil
        }
    }
}

func onMainThread(_ action: @escaping () -> Void) {
    if Thread.isMainThread {
        action()
    } else {
        DispatchQueue.main.async(execute: action)
    }
}
