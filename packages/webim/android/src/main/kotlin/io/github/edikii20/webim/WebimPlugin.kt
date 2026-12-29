package io.github.edikii20.webim

import android.content.Context
import io.flutter.embedding.engine.plugins.FlutterPlugin
import io.flutter.plugin.common.EventChannel
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel

private const val METHODS = "io.github.edikii20.webim/methods"
private const val EVENTS = "io.github.edikii20.webim/events"

class WebimPlugin : FlutterPlugin, MethodChannel.MethodCallHandler {
    private lateinit var context: Context
    private lateinit var methods: MethodChannel
    private lateinit var events: EventChannel
    private val feed = ChatFeed()
    private var chat: ChatSession? = null

    override fun onAttachedToEngine(binding: FlutterPlugin.FlutterPluginBinding) {
        context = binding.applicationContext
        methods = MethodChannel(binding.binaryMessenger, METHODS)
        methods.setMethodCallHandler(this)
        events = EventChannel(binding.binaryMessenger, EVENTS)
        events.setStreamHandler(feed)
    }

    override fun onDetachedFromEngine(binding: FlutterPlugin.FlutterPluginBinding) {
        closeChat()
        methods.setMethodCallHandler(null)
        events.setStreamHandler(null)
    }

    override fun onMethodCall(call: MethodCall, result: MethodChannel.Result) {
        val reply = Reply(result)
        try {
            when (call.method) {
                "open" -> {
                    closeChat()
                    chat = ChatSession.open(
                        context = context,
                        feed = feed,
                        accountName = call.required("accountName"),
                        location = call.required("location"),
                        visitorFields = call.argument("visitorFields"),
                        pushToken = call.argument("pushToken"),
                    )
                    reply.success()
                }
                "close" -> {
                    closeChat()
                    reply.success()
                }
                "lastMessages" -> openChat().lastMessages(call.required("limit"), reply)
                "previousMessages" -> openChat().previousMessages(call.required("limit"), reply)
                "sendText" -> {
                    openChat().sendText(call.required("text"))
                    reply.success()
                }
                "sendFile" -> openChat().sendFile(
                    bytes = call.required("bytes"),
                    name = call.required("name"),
                    mimeType = call.required("mimeType"),
                    cacheDir = context.cacheDir,
                    reply = reply,
                )
                "pressButton" -> openChat().pressButton(
                    requestId = call.required("requestId"),
                    buttonId = call.required("buttonId"),
                    reply = reply,
                )
                else -> result.notImplemented()
            }
        } catch (e: NoSessionException) {
            reply.error("no_session", e.message)
        } catch (e: Exception) {
            reply.error("failed", e.message)
        }
    }

    private fun openChat(): ChatSession = chat ?: throw NoSessionException()

    private fun closeChat() {
        val closing = chat
        chat = null
        closing?.close()
    }
}

private class NoSessionException : Exception("Чат Webim не открыт")

private fun <T : Any> MethodCall.required(name: String): T =
    requireNotNull(argument<T>(name)) { "Не передан параметр $name" }
