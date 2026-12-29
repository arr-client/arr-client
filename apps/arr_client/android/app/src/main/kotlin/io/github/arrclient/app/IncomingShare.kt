package io.github.arrclient.app

import android.content.Intent
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodChannel

class IncomingShare(messenger: BinaryMessenger, launch: Intent?, fresh: Boolean) {
    private val channel = MethodChannel(messenger, CHANNEL)
    private var waiting: String? = if (fresh) textOf(launch) else null

    init {
        channel.setMethodCallHandler { call, result ->
            if (call.method == "launchedWith") {
                val text = waiting
                waiting = null
                result.success(text)
            } else {
                result.notImplemented()
            }
        }
    }

    fun arrived(intent: Intent?) {
        textOf(intent)?.let { channel.invokeMethod("arrived", it) }
    }

    companion object {
        const val CHANNEL = "io.github.arrclient.app/incoming"
        const val LIMIT = 4096

        fun textOf(intent: Intent?): String? {
            if (intent == null) return null
            val fromHistory = intent.flags and Intent.FLAG_ACTIVITY_LAUNCHED_FROM_HISTORY
            if (fromHistory != 0) return null
            val text = when (intent.action) {
                Intent.ACTION_SEND ->
                    if (intent.type == "text/plain") {
                        intent.getCharSequenceExtra(Intent.EXTRA_TEXT)?.toString()
                    } else {
                        null
                    }
                Intent.ACTION_VIEW -> if (intent.scheme == "https") intent.dataString else null
                else -> null
            }
            if (text.isNullOrBlank()) return null
            return if (text.length > LIMIT) text.substring(0, LIMIT) else text
        }
    }
}
