import Foundation
import WebimMobileSDK

/// Открытый чат: сессия SDK и слежение за лентой.
final class ChatSession {
    private let session: WebimSession
    private let tracker: MessageTracker
    // SDK держит обработчик ошибок слабой ссылкой.
    private let failureLog: FailureLog

    init(
        feed: ChatFeed,
        accountName: String,
        location: String,
        visitorFields: String?,
        pushToken: String?
    ) throws {
        let failureLog = FailureLog()
        var builder = Webim.newSessionBuilder()
            .set(accountName: accountName)
            .set(location: location)
            .set(pageTitle: "")
            .set(fatalErrorHandler: failureLog)
        if let visitorFields = visitorFields, !visitorFields.isEmpty {
            builder = builder.set(visitorFieldsJSONData: Data(visitorFields.utf8))
        }
        if let pushToken = pushToken, !pushToken.isEmpty {
            builder = builder.set(remoteNotificationSystem: .apns).set(deviceToken: pushToken)
        }
        #if DEBUG
        // Подробный журнал содержит переписку и данные входа.
        builder = builder.set(webimLogger: DebugLog.shared, verbosityLevel: .verbose)
        #endif

        let session = try builder.build()
        do {
            try session.resume()
            tracker = try session.getStream().newMessageTracker(messageListener: feed)
        } catch {
            try? session.destroy()
            throw error
        }
        self.session = session
        self.failureLog = failureLog
    }

    func lastMessages(limit: Int, reply: Reply) throws {
        try tracker.getLastMessages(byLimit: limit) { messages in
            reply.success(messages.map { $0.toMap() })
        }
    }

    func previousMessages(limit: Int, reply: Reply) throws {
        try tracker.getNextMessages(byLimit: limit) { messages in
            reply.success(messages.map { $0.toMap() })
        }
    }

    func sendText(_ text: String) throws {
        _ = try session.getStream().send(message: text)
    }

    /// Итог загрузки SDK показывает в ленте состоянием вложения. Пустой
    /// идентификатор означает, что файл не принят и в ленту не попал.
    func sendFile(_ bytes: Data, name: String, mimeType: String) throws {
        let id = try session.getStream().send(
            file: bytes,
            filename: name,
            mimeType: mimeType,
            completionHandler: nil
        )
        if id.isEmpty { throw ChatError.fileRejected }
    }

    func pressButton(requestId: String, buttonId: String, reply: Reply) throws {
        try session.getStream().sendKeyboardRequest(
            buttonID: buttonId,
            messageCurrentChatID: requestId,
            completionHandler: ButtonPress(reply)
        )
    }

    func close() {
        try? tracker.destroy()
        try? session.destroy()
    }
}

private final class ButtonPress: SendKeyboardRequestCompletionHandler {
    private let reply: Reply

    init(_ reply: Reply) {
        self.reply = reply
    }

    func onSuccess(messageID: String) {
        reply.success()
    }

    func onFailure(messageID: String, error: KeyboardResponseError) {
        reply.error("button_rejected", String(describing: error))
    }
}

private final class FailureLog: FatalErrorHandler {
    func on(error: WebimError) {
        NSLog("Webim: чат остановлен, %@", String(describing: error.getErrorType()))
    }
}

#if DEBUG
private final class DebugLog: WebimLogger {
    static let shared = DebugLog()

    func log(entry: String) {
        print("Webim: \(entry)")
    }
}
#endif
