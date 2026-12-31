package io.github.arrclient.app

import android.content.Context
import android.content.SharedPreferences
import java.io.File

class WidgetStore(private val context: Context) {
    private val preferences: SharedPreferences =
        context.getSharedPreferences(WidgetRules.PREFERENCES, Context.MODE_PRIVATE)

    val title: String? get() = preferences.getString(WidgetRules.KEY_TITLE, null)
    val state: String? get() = preferences.getString(WidgetRules.KEY_STATE, null)
    val ready: Boolean get() = preferences.getBoolean(WidgetRules.KEY_READY, false)
    val route: String? get() = preferences.getString(WidgetRules.KEY_ROUTE, null)
    val poster: String? get() = preferences.getString(WidgetRules.KEY_POSTER, null)

    fun save(arguments: Map<*, *>): Boolean {
        val title = WidgetRules.text(arguments[WidgetRules.KEY_TITLE], WidgetRules.LONGEST_TITLE)
        val state = WidgetRules.text(arguments[WidgetRules.KEY_STATE], WidgetRules.LONGEST_STATE)
        val route = arguments[WidgetRules.KEY_ROUTE] as? String
        if (title == null || state == null || !WidgetRules.safe(route)) {
            clear()
            return false
        }
        val poster = (arguments[WidgetRules.KEY_POSTER] as? ByteArray)?.takeIf { it.size <= WidgetRules.LONGEST_POSTER }?.let { write(it) }
        preferences.edit()
            .clear()
            .putString(WidgetRules.KEY_TITLE, title)
            .putString(WidgetRules.KEY_STATE, state)
            .putBoolean(WidgetRules.KEY_READY, arguments[WidgetRules.KEY_READY] == true)
            .putString(WidgetRules.KEY_ROUTE, route)
            .putString(WidgetRules.KEY_POSTER, poster)
            .apply()
        if (poster == null) file().delete()
        return true
    }

    fun clear() {
        preferences.edit().clear().apply()
        file().delete()
    }

    private fun file(): File = File(File(context.filesDir, WidgetRules.POSTER_DIRECTORY), WidgetRules.POSTER_FILE)

    private fun write(bytes: ByteArray): String? {
        val target = file()
        val folder = target.parentFile ?: return null
        if (!folder.isDirectory && !folder.mkdirs()) return null
        val next = File(folder, WidgetRules.POSTER_FILE + ".new")
        next.writeBytes(bytes)
        if (!next.renameTo(target)) return null
        return target.path
    }
}
