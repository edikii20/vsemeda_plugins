package io.github.edikii20.webim

import android.os.Handler
import android.os.Looper
import io.flutter.plugin.common.MethodChannel

/** Отвечает во Flutter ровно один раз и только из главного потока. */
internal class Reply(private val result: MethodChannel.Result) {
    private var sent = false

    fun success(value: Any? = null) = send { result.success(value) }

    fun error(code: String, message: String?) = send { result.error(code, message, null) }

    private fun send(action: () -> Unit) = onMainThread {
        if (!sent) {
            sent = true
            action()
        }
    }
}

private val mainHandler = Handler(Looper.getMainLooper())

internal fun onMainThread(action: () -> Unit) {
    if (Looper.myLooper() == Looper.getMainLooper()) action() else mainHandler.post(action)
}
