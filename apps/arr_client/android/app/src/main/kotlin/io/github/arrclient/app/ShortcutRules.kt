package io.github.arrclient.app

object ShortcutRules {
    const val CHANNEL = "io.github.arrclient.app/shortcuts"
    const val ACTION = "io.github.arrclient.app.SHORTCUT"
    const val EXTRA = "shortcut"
    const val LAUNCHED_FROM_HISTORY = 0x00100000

    fun shortcutOf(action: String?, extra: String?, flags: Int): String? =
        if (action == ACTION && (flags and LAUNCHED_FROM_HISTORY) == 0) extra else null

    fun firstOf(restored: Boolean, action: String?, extra: String?, flags: Int): FirstShortcut =
        FirstShortcut(if (restored) null else shortcutOf(action, extra, flags))
}

class FirstShortcut(private var pending: String?) {
    fun take(): String? {
        val shortcut = pending
        pending = null
        return shortcut
    }
}
