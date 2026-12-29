import Flutter
import WebimMobileSDK

/// Передаёт изменения ленты во Flutter.
final class ChatFeed: NSObject, FlutterStreamHandler, MessageListener {
    private var sink: FlutterEventSink?

    func onListen(withArguments arguments: Any?, eventSink events: @escaping FlutterEventSink) -> FlutterError? {
        sink = events
        return nil
    }

    func onCancel(withArguments arguments: Any?) -> FlutterError? {
        sink = nil
        return nil
    }

    func added(message newMessage: Message, after previousMessage: Message?) {
        send(["event": "added", "message": newMessage.toMap()])
    }

    func changed(message oldVersion: Message, to newVersion: Message) {
        send(["event": "changed", "from": oldVersion.toMap(), "message": newVersion.toMap()])
    }

    func removed(message: Message) {
        send(["event": "removed", "message": message.toMap()])
    }

    func removedAllMessages() {
        send(["event": "cleared"])
    }

    private func send(_ event: [String: Any]) {
        onMainThread { self.sink?(event) }
    }
}
