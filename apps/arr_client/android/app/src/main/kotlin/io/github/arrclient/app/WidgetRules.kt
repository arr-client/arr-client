package io.github.arrclient.app

object WidgetRules {
    const val CHANNEL = "io.github.arrclient.app/widget"
    const val ACTION_OPEN = "io.github.arrclient.app.WIDGET_OPEN"
    const val EXTRA_ROUTE = "route"
    const val ROUTE_PREFIX = "/instances/"
    const val LONGEST_ROUTE = 512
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
            !route.contains("..")

    fun text(value: Any?, longest: Int): String? =
        (value as? String)?.trim()?.take(longest)?.takeIf { it.isNotEmpty() }

    fun shown(title: String?, route: String?): Boolean = !title.isNullOrEmpty() && safe(route)
}
