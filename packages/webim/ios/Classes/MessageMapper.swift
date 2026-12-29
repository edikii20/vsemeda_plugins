import WebimMobileSDK

extension Message {
    func toMap() -> [String: Any] {
        filled([
            "id": getID(),
            "serverId": getServerSideID(),
            "type": getType().sdkName,
            "time": Int64((getTime().timeIntervalSince1970 * 1000).rounded()),
            "text": getText(),
            "isSent": getSendStatus() == .sent,
            "isRead": isReadByOperator(),
            "senderName": getSenderName(),
            "senderAvatarUrl": getSenderAvatarFullURL()?.absoluteString,
            "attachment": getData()?.getAttachment()?.toMap(),
            "keyboard": getKeyboard()?.toMap(requestId: getCurrentChatID()),
            "pressedButton": getKeyboardRequest()?.getButton().toMap(),
        ])
    }
}

private extension MessageType {
    var sdkName: String {
        switch self {
        case .actionRequest: return "ACTION_REQUEST"
        case .contactInformationRequest: return "CONTACT_REQUEST"
        case .fileFromOperator: return "FILE_FROM_OPERATOR"
        case .fileFromVisitor: return "FILE_FROM_VISITOR"
        case .info: return "INFO"
        case .keyboard: return "KEYBOARD"
        case .keyboardResponse: return "KEYBOARD_RESPONSE"
        case .operatorMessage: return "OPERATOR"
        case .operatorBusy: return "OPERATOR_BUSY"
        case .stickerVisitor: return "STICKER_VISITOR"
        case .visitorMessage: return "VISITOR"
        }
    }
}

private extension MessageAttachment {
    func toMap() -> [String: Any] {
        let files = getFilesInfo().isEmpty ? [getFileInfo()] : getFilesInfo()
        return filled([
            "state": getState().sdkName,
            "files": files.map { $0.toMap() },
            "errorMessage": getErrorMessage(),
        ])
    }
}

private extension AttachmentState {
    var sdkName: String {
        switch self {
        case .error: return "ERROR"
        case .externalChecks: return "EXTERNAL_CHECKS"
        case .ready: return "READY"
        case .upload: return "UPLOAD"
        }
    }
}

private extension FileInfo {
    func toMap() -> [String: Any] {
        filled([
            "name": getFileName(),
            "mimeType": getContentType(),
            "url": getURL()?.absoluteString,
            "size": getSize(),
        ])
    }
}

private extension Keyboard {
    func toMap(requestId: String?) -> [String: Any] {
        filled([
            "state": getState().sdkName,
            "requestId": requestId,
            "buttons": getButtons().flatMap { $0 }.map { $0.toMap() },
        ])
    }
}

private extension KeyboardState {
    var sdkName: String {
        switch self {
        case .pending: return "PENDING"
        case .completed: return "COMPLETED"
        case .canceled: return "CANCELLED"
        }
    }
}

private extension KeyboardButton {
    func toMap() -> [String: Any] {
        ["id": getID(), "text": getText()]
    }
}

/// Убирает пустые значения: во Flutter отсутствующий ключ читается как null.
private func filled(_ map: [String: Any?]) -> [String: Any] {
    map.compactMapValues { $0 }
}
