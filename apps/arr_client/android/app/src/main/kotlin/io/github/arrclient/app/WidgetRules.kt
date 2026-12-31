package io.github.arrclient.app

import java.io.ByteArrayOutputStream
import java.nio.ByteBuffer
import java.nio.charset.CharacterCodingException
import java.nio.charset.CodingErrorAction

object WidgetRules {
    const val CHANNEL = "io.github.arrclient.app/widget"
    const val ACTION_OPEN = "io.github.arrclient.app.WIDGET_OPEN"
    const val EXTRA_ROUTE = "route"
    const val ROUTE_PREFIX = "/instances/"
    const val LONGEST_ROUTE = 512
    const val MAX_ASCII = 127
    const val LONGEST_TITLE = 200
    const val LONGEST_STATE = 60
    const val LONGEST_POSTER = 2 * 1024 * 1024
    const val KEY_TITLE = "title"
    const val KEY_STATE = "state"
    const val KEY_READY = "ready"
    const val KEY_ROUTE = "route"
    const val KEY_POSTER = "poster"
    const val POSTER_FILE = "poster.png"
    const val POSTER_DIRECTORY = "widget"
    const val PREFERENCES = "tonight_widget"

    fun routeOf(action: String?, extra: String?, flags: Int): String? =
        if (action == ACTION_OPEN && (flags and ShortcutRules.LAUNCHED_FROM_HISTORY) == 0 && safe(extra)) extra else null

    fun firstOf(restored: Boolean, action: String?, extra: String?, flags: Int): FirstShortcut =
        FirstShortcut(if (restored) null else routeOf(action, extra, flags))

    fun safe(route: String?): Boolean =
        route != null &&
            route.length <= LONGEST_ROUTE &&
            route.startsWith(ROUTE_PREFIX) &&
            pathIsPlain(route)

    fun pathIsPlain(route: String): Boolean {
        val end = route.indexOfFirst { it == '?' || it == '#' }
        val path = if (end < 0) route else route.substring(0, end)
        for (segment in path.split('/')) {
            val decoded = decode(segment) ?: return false
            if (decoded == "." || decoded == "..") return false
        }
        return true
    }

    fun decode(segment: String): String? {
        val text = StringBuilder()
        val bytes = ByteArrayOutputStream()
        var at = 0
        while (at < segment.length) {
            val char = segment[at]
            if (char.code > MAX_ASCII) return null
            if (char == '%') {
                val high = digit(segment.getOrNull(at + 1))
                val low = digit(segment.getOrNull(at + 2))
                if (high < 0 || low < 0) return null
                bytes.write(high * 16 + low)
                at += 3
            } else {
                if (!flush(bytes, text)) return null
                text.append(char)
                at += 1
            }
        }
        return if (flush(bytes, text)) text.toString() else null
    }

    private fun digit(char: Char?): Int {
        if (char == null) return -1
        return when (char) {
            in '0'..'9' -> char - '0'
            in 'a'..'f' -> char - 'a' + 10
            in 'A'..'F' -> char - 'A' + 10
            else -> -1
        }
    }

    private fun flush(bytes: ByteArrayOutputStream, text: StringBuilder): Boolean {
        if (bytes.size() == 0) return true
        val decoder = Charsets.UTF_8.newDecoder()
            .onMalformedInput(CodingErrorAction.REPORT)
            .onUnmappableCharacter(CodingErrorAction.REPORT)
        try {
            text.append(decoder.decode(ByteBuffer.wrap(bytes.toByteArray())))
        } catch (error: CharacterCodingException) {
            return false
        }
        bytes.reset()
        return true
    }

    fun text(value: Any?, longest: Int): String? =
        (value as? String)?.trim()?.take(longest)?.takeIf { it.isNotEmpty() }

    fun shown(title: String?, route: String?): Boolean = !title.isNullOrEmpty() && safe(route)
}
