package io.github.edikii20.webim

import android.content.Context
import android.content.pm.ApplicationInfo
import android.util.Log
import ru.webim.android.sdk.Message
import ru.webim.android.sdk.MessageStream.SendFileCallback
import ru.webim.android.sdk.MessageStream.SendKeyboardCallback
import ru.webim.android.sdk.MessageTracker
import ru.webim.android.sdk.Webim
import ru.webim.android.sdk.WebimError
import ru.webim.android.sdk.WebimLog
import ru.webim.android.sdk.WebimSession
import java.io.File

private const val TAG = "Webim"

/** Открытый чат: сессия SDK и слежение за лентой. */
internal class ChatSession private constructor(
    private val session: WebimSession,
    private val tracker: MessageTracker,
) {
    fun lastMessages(limit: Int, reply: Reply) =
        tracker.getLastMessages(limit) { reply.success(it.map(Message::toMap)) }

    fun previousMessages(limit: Int, reply: Reply) =
        tracker.getNextMessages(limit) { reply.success(it.map(Message::toMap)) }

    fun sendText(text: String) {
        session.stream.sendMessage(text)
    }

    /**
     * SDK читает файл с диска всё время загрузки, поэтому временная копия
     * живёт до ответа сервера.
     */
    fun sendFile(bytes: ByteArray, name: String, mimeType: String, cacheDir: File, reply: Reply) {
        val copy = File.createTempFile("webim", null, cacheDir)
        try {
            copy.writeBytes(bytes)
            session.stream.sendFile(copy, name, mimeType, object : SendFileCallback {
                override fun onProgress(id: Message.Id, sentBytes: Long) = Unit

                override fun onSuccess(id: Message.Id) {
                    copy.delete()
                    reply.success()
                }

                override fun onFailure(
                    id: Message.Id,
                    error: WebimError<SendFileCallback.SendFileError>,
                ) {
                    copy.delete()
                    reply.error(error.errorType.name, error.errorString)
                }
            })
        } catch (e: Exception) {
            copy.delete()
            throw e
        }
    }

    fun pressButton(requestId: String, buttonId: String, reply: Reply) =
        session.stream.sendKeyboardRequest(requestId, buttonId, object : SendKeyboardCallback {
            override fun onSuccess(messageId: Message.Id) = reply.success()

            override fun onFailure(
                messageId: Message.Id,
                error: WebimError<SendKeyboardCallback.SendKeyboardError>,
            ) = reply.error(error.errorType.name, error.errorString)
        })

    fun close() = session.destroy()

    companion object {
        fun open(
            context: Context,
            feed: ChatFeed,
            accountName: String,
            location: String,
            visitorFields: String?,
            pushToken: String?,
        ): ChatSession {
            // Подробный журнал содержит переписку и данные входа.
            val isDebug = context.applicationInfo.flags and ApplicationInfo.FLAG_DEBUGGABLE != 0
            val logger = if (isDebug) WebimLog { Log.d(TAG, it) } else null
            val builder = Webim.newSessionBuilder()
                .setContext(context)
                .setAccountName(accountName)
                .setLocation(location)
                .setLogger(logger, Webim.SessionBuilder.WebimLogVerbosityLevel.VERBOSE)
                .setErrorHandler { Log.w(TAG, "Чат остановлен: ${it.errorType}") }
                .setNotFatalErrorHandler { Log.w(TAG, "Сбой связи: ${it.errorType}") }
            if (!visitorFields.isNullOrEmpty()) builder.setVisitorFieldsJson(visitorFields)
            if (!pushToken.isNullOrEmpty()) {
                builder.setPushSystem(Webim.PushSystem.FCM).setPushToken(pushToken)
            }
            val session = builder.build()
            try {
                session.resume()
                return ChatSession(session, session.stream.newMessageTracker(feed))
            } catch (e: Exception) {
                session.destroy()
                throw e
            }
        }
    }
}
