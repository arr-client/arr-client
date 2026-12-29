package io.github.arrclient.app

import android.content.Intent
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodChannel

class ShortcutIntents(messenger: BinaryMessenger, first: Intent?) {
    private var pending: String? = first?.let { shortcutOf(it) }
    private val channel = MethodChannel(messenger, CHANNEL)

    init {
        channel.setMethodCallHandler { call, result ->
            if (call.method == "initial") {
                val shortcut = pending
                pending = null
                result.success(shortcut)
            } else {
                result.notImplemented()
            }
        }
    }

    fun onNewIntent(intent: Intent) {
        shortcutOf(intent)?.let { channel.invokeMethod("opened", it) }
    }

    companion object {
        const val CHANNEL = "io.github.arrclient.app/shortcuts"
        const val ACTION = "io.github.arrclient.app.SHORTCUT"
        const val EXTRA = "shortcut"

        fun shortcutOf(intent: Intent): String? =
            if (intent.action == ACTION) intent.getStringExtra(EXTRA) else null
    }
}
