package io.github.arrclient.app

import android.content.Intent
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodChannel

class ShortcutIntents(messenger: BinaryMessenger, restored: Boolean, first: Intent?) {
    private val firstShortcut = ShortcutRules.firstOf(
        restored,
        first?.action,
        first?.getStringExtra(ShortcutRules.EXTRA),
        first?.flags ?: 0,
    )
    private val channel = MethodChannel(messenger, ShortcutRules.CHANNEL)

    init {
        channel.setMethodCallHandler { call, result ->
            if (call.method == "initial") {
                result.success(firstShortcut.take())
            } else {
                result.notImplemented()
            }
        }
    }

    fun onNewIntent(intent: Intent) {
        val shortcut = ShortcutRules.shortcutOf(
            intent.action,
            intent.getStringExtra(ShortcutRules.EXTRA),
            intent.flags,
        )
        if (shortcut != null) channel.invokeMethod("opened", shortcut)
    }
}
