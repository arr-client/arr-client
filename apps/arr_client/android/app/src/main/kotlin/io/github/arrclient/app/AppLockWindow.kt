package io.github.arrclient.app

import android.app.Activity
import android.os.SystemClock
import android.util.TypedValue
import android.view.View
import android.view.ViewGroup
import android.view.WindowManager
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodChannel

/**
 * The window's part of app lock, for SystemDeviceLock in lib/app/lock/device_lock.dart.
 *
 * While protected, the window is secure, which keeps it out of recent apps and screenshots, and a
 * plain cover is put over it when the activity stops, so that what Flutter drew last is not seen on
 * the way back before Dart has decided whether to show it.
 */
class AppLockWindow(private val activity: Activity) {
    /** Asking for the screen lock where that is a screen of its own. */
    val question = ScreenLockQuestion(activity)

    // Until Dart has read the setting.
    private var protected = true
    private var started = true
    private var cover: View? = null

    // The first time the activity stopped since Dart last uncovered.
    private var leftAt: Long? = null

    fun attach(messenger: BinaryMessenger) {
        MethodChannel(messenger, "io.github.arrclient.app/lock")
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "protect" -> {
                        protect(call.arguments == true)
                        result.success(null)
                    }
                    // Counts the time the device slept, and no one can set this clock.
                    "awayMillis" ->
                        result.success(leftAt?.let { SystemClock.elapsedRealtime() - it })
                    "uncover" -> {
                        // Not when it stopped again since Dart asked.
                        if (started) {
                            // Kept while Dart has not decided about the absence.
                            if (call.arguments != true) leftAt = null
                            removeCover()
                        }
                        result.success(null)
                    }
                    "confirm" -> {
                        val title = call.argument<String>("title")
                        val reason = call.argument<String>("reason")
                        if (title == null || reason == null) {
                            result.error("arguments", null, null)
                        } else {
                            question.ask(title, reason, call.argument("change"), started, result)
                        }
                    }
                    "passedChange" -> result.success(question.takePassedChange())
                    // A new engine, so a new Dart, which starts locked.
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

    /** Call before anything is shown. */
    fun secure() = activity.window.addFlags(WindowManager.LayoutParams.FLAG_SECURE)

    private val screen = OnScreen()

    /** Whether the app is on screen and can be used. */
    val onScreen: Boolean
        get() = screen.value

    fun onResume() {
        if (screen.resumed(true)) question.onScreen()
    }

    fun onPause() {
        screen.resumed(false)
    }

    // Before Flutter is told that the app is back, so that the answer is not after it.
    fun onWindowFocusChanged(hasFocus: Boolean) {
        if (screen.focused(hasFocus)) question.onScreen()
    }

    fun onStart() {
        started = true
    }

    fun onStop() {
        question.onStop()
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
        // Takes the touches meant for what is under it.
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
