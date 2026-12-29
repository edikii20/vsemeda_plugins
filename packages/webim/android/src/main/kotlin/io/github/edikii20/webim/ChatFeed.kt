package io.github.edikii20.webim

import io.flutter.plugin.common.EventChannel
import ru.webim.android.sdk.Message
import ru.webim.android.sdk.MessageListener

/** Передаёт изменения ленты во Flutter. */
internal class ChatFeed : MessageListener, EventChannel.StreamHandler {
    private var sink: EventChannel.EventSink? = null

    override fun onListen(arguments: Any?, events: EventChannel.EventSink?) {
        sink = events
    }

    override fun onCancel(arguments: Any?) {
        sink = null
    }

    override fun messageAdded(before: Message?, message: Message) =
        send(mapOf("event" to "added", "message" to message.toMap()))

    override fun messageChanged(from: Message, to: Message) =
        send(mapOf("event" to "changed", "from" to from.toMap(), "message" to to.toMap()))

    override fun messageRemoved(message: Message) =
        send(mapOf("event" to "removed", "message" to message.toMap()))

    override fun allMessagesRemoved() = send(mapOf("event" to "cleared"))

    private fun send(event: Map<String, Any?>) = onMainThread { sink?.success(event) }
}
