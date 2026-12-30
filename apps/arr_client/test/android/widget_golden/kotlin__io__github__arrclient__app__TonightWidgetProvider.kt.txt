package io.github.arrclient.app

import android.app.PendingIntent
import android.appwidget.AppWidgetManager
import android.appwidget.AppWidgetProvider
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.graphics.BitmapFactory
import android.view.View
import android.widget.RemoteViews

class TonightWidgetProvider : AppWidgetProvider() {
    override fun onUpdate(context: Context, manager: AppWidgetManager, ids: IntArray) {
        render(context, manager, ids)
    }

    companion object {
        fun refresh(context: Context) {
            val manager = AppWidgetManager.getInstance(context)
            val ids = manager.getAppWidgetIds(ComponentName(context, TonightWidgetProvider::class.java))
            if (ids.isNotEmpty()) render(context, manager, ids)
        }

        private fun render(context: Context, manager: AppWidgetManager, ids: IntArray) {
            val store = WidgetStore(context)
            val title = store.title
            val route = store.route
            val views = RemoteViews(context.packageName, R.layout.widget_tonight)
            if (WidgetRules.shown(title, route)) {
                showPick(context, views, store, title!!, route!!)
            } else {
                showEmpty(context, views)
            }
            manager.updateAppWidget(ids, views)
        }

        private fun showPick(context: Context, views: RemoteViews, store: WidgetStore, title: String, route: String) {
            views.setViewVisibility(R.id.widget_pick, View.VISIBLE)
            views.setViewVisibility(R.id.widget_empty, View.GONE)
            views.setTextViewText(R.id.widget_title, title)
            views.setTextViewText(R.id.widget_state, store.state)
            val ready = store.ready
            views.setInt(
                R.id.widget_state_corner,
                "setBackgroundResource",
                if (ready) R.drawable.widget_state_ready else R.drawable.widget_state_waiting,
            )
            views.setImageViewResource(
                R.id.widget_state_icon,
                if (ready) R.drawable.ic_widget_ready else R.drawable.ic_widget_waiting,
            )
            val bitmap = store.poster?.let { BitmapFactory.decodeFile(it) }
            if (bitmap == null) {
                views.setImageViewResource(R.id.widget_poster, R.drawable.widget_poster_missing)
            } else {
                views.setImageViewBitmap(R.id.widget_poster, bitmap)
            }
            views.setContentDescription(R.id.widget_poster, context.getString(R.string.widget_open_title, title))
            views.setOnClickPendingIntent(R.id.widget_poster, open(context, route))
            views.setOnClickPendingIntent(R.id.widget_else, shortcut(context))
        }

        private fun showEmpty(context: Context, views: RemoteViews) {
            views.setViewVisibility(R.id.widget_pick, View.GONE)
            views.setViewVisibility(R.id.widget_empty, View.VISIBLE)
            views.setOnClickPendingIntent(R.id.widget_empty, launcher(context))
        }

        private fun open(context: Context, route: String): PendingIntent {
            val intent = Intent(context, MainActivity::class.java)
                .setAction(WidgetRules.ACTION_OPEN)
                .putExtra(WidgetRules.EXTRA_ROUTE, route)
                .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_SINGLE_TOP)
            return PendingIntent.getActivity(context, 1, intent, flags())
        }

        private fun shortcut(context: Context): PendingIntent {
            val intent = Intent(context, MainActivity::class.java)
                .setAction(ShortcutRules.ACTION)
                .putExtra(ShortcutRules.EXTRA, "tonight")
                .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_SINGLE_TOP)
            return PendingIntent.getActivity(context, 2, intent, flags())
        }

        private fun launcher(context: Context): PendingIntent {
            val intent = Intent(context, MainActivity::class.java)
                .setAction(Intent.ACTION_MAIN)
                .addCategory(Intent.CATEGORY_LAUNCHER)
                .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_SINGLE_TOP)
            return PendingIntent.getActivity(context, 3, intent, flags())
        }

        private fun flags(): Int = PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
    }
}
