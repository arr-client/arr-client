package io.github.arrclient.app

import android.app.Activity
import android.os.Build
import android.os.SystemClock
import android.util.TypedValue
import android.view.View
import android.view.ViewGroup
import android.view.WindowManager
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodChannel

class AppLockWindow(private val activity: Activity) {
    private var protected = true
    private var started = true
    private var cover: View? = null

    private var leftAt: Long? = null

    fun attach(messenger: BinaryMessenger) {
        MethodChannel(messenger, "io.github.arrclient.app/lock")
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "sdkInt" -> result.success(Build.VERSION.SDK_INT)
                    "protect" -> {
                        protect(call.arguments == true)
                        result.success(null)
                    }
                    "awayMillis" ->
                        result.success(leftAt?.let { SystemClock.elapsedRealtime() - it })
                    "uncover" -> {
                        if (started) {
                            if (call.arguments != true) leftAt = null
                            removeCover()
                        }
                        result.success(null)
                    }
                    "restart" -> {
                        result.success(null)
                        activity.recreate()
                    }
                    "leave" -> {
                        activity.moveTaskToBack(true)
                        result.success(null)
                    }
                    else -> result.notImplemented()
                }
            }
    }

    fun secure() = activity.window.addFlags(WindowManager.LayoutParams.FLAG_SECURE)

    fun onStart() {
        started = true
    }

    fun onStop() {
        started = false
        if (leftAt == null) leftAt = SystemClock.elapsedRealtime()
        if (protected) addCover()
    }

    private fun protect(on: Boolean) {
        protected = on
        if (on) {
            secure()
        } else {
            activity.window.clearFlags(WindowManager.LayoutParams.FLAG_SECURE)
            removeCover()
        }
    }

    private fun addCover() {
        if (cover != null) return
        val background = TypedValue()
        activity.theme.resolveAttribute(android.R.attr.colorBackground, background, true)
        val view = View(activity)
        view.setBackgroundColor(background.data)
        view.isClickable = true
        view.importantForAccessibility = View.IMPORTANT_FOR_ACCESSIBILITY_NO
        activity.addContentView(
            view,
            ViewGroup.LayoutParams(
                ViewGroup.LayoutParams.MATCH_PARENT,
                ViewGroup.LayoutParams.MATCH_PARENT,
            ),
        )
        cover = view
    }

    private fun removeCover() {
        cover?.let { (it.parent as? ViewGroup)?.removeView(it) }
        cover = null
    }
}
