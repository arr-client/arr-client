package io.github.arrclient.app

import android.content.Context
import android.content.Intent
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodChannel

class WidgetIntents(
    private val context: Context,
    messenger: BinaryMessenger,
    restored: Boolean,
    first: Intent?,
) {
    private val firstRoute = WidgetRules.firstOf(
        restored,
        first?.action,
        first?.getStringExtra(WidgetRules.EXTRA_ROUTE),
        first?.flags ?: 0,
    )
    private val channel = MethodChannel(messenger, WidgetRules.CHANNEL)

    init {
        channel.setMethodCallHandler { call, result ->
            when (call.method) {
                "initial" -> result.success(firstRoute.take())
                "update" -> {
                    val arguments = call.arguments as? Map<*, *>
                    if (arguments != null) WidgetStore(context).save(arguments) else WidgetStore(context).clear()
                    TonightWidgetProvider.refresh(context)
                    result.success(null)
                }
                "clear" -> {
                    WidgetStore(context).clear()
                    TonightWidgetProvider.refresh(context)
                    result.success(null)
                }
                else -> result.notImplemented()
            }
        }
    }

    fun onNewIntent(intent: Intent) {
        val route = WidgetRules.routeOf(
            intent.action,
            intent.getStringExtra(WidgetRules.EXTRA_ROUTE),
            intent.flags,
        )
        if (route != null) channel.invokeMethod("opened", route)
    }
}
