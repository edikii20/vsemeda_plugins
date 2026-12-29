import Flutter

public final class WebimPlugin: NSObject, FlutterPlugin {
    private let feed = ChatFeed()
    private var chat: ChatSession?

    public static func register(with registrar: FlutterPluginRegistrar) {
        let plugin = WebimPlugin()
        let methods = FlutterMethodChannel(
            name: "io.github.edikii20.webim/methods",
            binaryMessenger: registrar.messenger()
        )
        registrar.addMethodCallDelegate(plugin, channel: methods)
        let events = FlutterEventChannel(
            name: "io.github.edikii20.webim/events",
            binaryMessenger: registrar.messenger()
        )
        events.setStreamHandler(plugin.feed)
    }

    public func detachFromEngine(for registrar: FlutterPluginRegistrar) {
        closeChat()
    }

    public func handle(_ call: FlutterMethodCall, result: @escaping FlutterResult) {
        let reply = Reply(result)
        do {
            switch call.method {
            case "open":
                closeChat()
                chat = try ChatSession(
                    feed: feed,
                    accountName: call.required("accountName"),
                    location: call.required("location"),
                    visitorFields: call.optional("visitorFields"),
                    pushToken: call.optional("pushToken")
                )
                reply.success()
            case "close":
                closeChat()
                reply.success()
            case "lastMessages":
                try openChat().lastMessages(limit: call.required("limit"), reply: reply)
            case "previousMessages":
                try openChat().previousMessages(limit: call.required("limit"), reply: reply)
            case "sendText":
                try openChat().sendText(call.required("text"))
                reply.success()
            case "sendFile":
                let bytes: FlutterStandardTypedData = try call.required("bytes")
                try openChat().sendFile(
                    bytes.data,
                    name: call.required("name"),
                    mimeType: call.required("mimeType")
                )
                reply.success()
            case "pressButton":
                try openChat().pressButton(
                    requestId: call.required("requestId"),
                    buttonId: call.required("buttonId"),
                    reply: reply
                )
            default:
                result(FlutterMethodNotImplemented)
            }
        } catch ChatError.noSession {
            reply.error("no_session", "Чат Webim не открыт")
        } catch {
            reply.error("failed", String(describing: error))
        }
    }

    private func openChat() throws -> ChatSession {
        guard let chat = chat else { throw ChatError.noSession }
        return chat
    }

    private func closeChat() {
        chat?.close()
        chat = nil
    }
}

enum ChatError: Error {
    case noSession
    case missingArgument(String)
    case fileRejected
}

private extension FlutterMethodCall {
    func optional<T>(_ name: String) -> T? {
        (arguments as? [String: Any])?[name] as? T
    }

    func required<T>(_ name: String) throws -> T {
        guard let value: T = optional(name) else { throw ChatError.missingArgument(name) }
        return value
    }
}
