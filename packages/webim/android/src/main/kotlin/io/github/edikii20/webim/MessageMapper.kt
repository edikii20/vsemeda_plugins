package io.github.edikii20.webim

import ru.webim.android.sdk.Message

internal fun Message.toMap(): Map<String, Any?> = mapOf(
    "id" to (clientSideId?.toString().orEmpty().ifEmpty { serverSideId.orEmpty() }),
    "serverId" to serverSideId,
    "type" to type.name,
    "time" to time,
    "text" to text,
    "isSent" to (sendStatus == Message.SendStatus.SENT),
    "isRead" to isReadByOperator,
    "senderName" to senderName,
    "senderAvatarUrl" to senderAvatarUrl,
    "attachment" to attachment?.toMap(),
    "keyboard" to keyboard?.toMap(requestId = serverSideId),
    "pressedButton" to keyboardRequest?.buttons?.toMap(),
)

private fun Message.Attachment.toMap(): Map<String, Any?> = mapOf(
    "state" to state?.name,
    "files" to (filesInfo.orEmpty().ifEmpty { listOfNotNull(fileInfo) }).map { it.toMap() },
    "errorMessage" to errorMessage,
)

private fun Message.FileInfo.toMap(): Map<String, Any?> = mapOf(
    "name" to fileName,
    "mimeType" to contentType,
    "url" to url,
    "size" to size,
)

private fun Message.Keyboard.toMap(requestId: String?): Map<String, Any?> = mapOf(
    "state" to state?.name,
    "requestId" to requestId,
    "buttons" to buttons.orEmpty().flatten().map { it.toMap() },
)

private fun Message.KeyboardButtons.toMap(): Map<String, Any?> = mapOf(
    "id" to id,
    "text" to text,
)
