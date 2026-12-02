package io.github.arrclient.app

import android.app.Activity
import android.app.KeyguardManager
import android.content.Context
import android.content.Intent
import android.os.Build
import android.os.Bundle
import android.os.SystemClock
import io.flutter.plugin.common.MethodChannel

/**
 * Asking for the device's screen lock up to Android 10, where that is a screen of its own, for
 * SystemDeviceLock in lib/app/lock/device_lock.dart. From Android 11 the system's dialog is used
 * instead, through local_auth.
 *
 * The system may destroy this activity, and with it Dart, while that screen is over it ("Don't
 * keep activities", or too little memory), and gives the answer to the activity made again. A
 * library that holds the question in memory loses it there and asks again, every time. So the
 * answer is kept here until the restarted app takes it.
 */
class ScreenLockQuestion(private val activity: Activity) {
    // Who is waiting; gone if the activity was destroyed meanwhile.
    private var waiting: MethodChannel.Result? = null

    // Counts the time the device slept, and no one can set this clock.
    private val memory = ScreenLockMemory { SystemClock.elapsedRealtime() }

    /** Asks, unless there is an answer to a question to unlock that no one has received. */
    fun ask(title: String, text: String, change: String?, onScreen: Boolean, result: MethodChannel.Result) {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.R) {
            result.success("system")
            return
        }
        if (change == null) {
            memory.takeAnswer()?.let {
                result.success(word(it))
                return
            }
        }
        val keyguard = activity.getSystemService(Context.KEYGUARD_SERVICE) as KeyguardManager
        @Suppress("DEPRECATION")
        val intent = keyguard.createConfirmDeviceCredentialIntent(title, text)
        if (intent == null) {
            result.success("noScreenLock")
        } else if (!onScreen || waiting != null) {
            // Off screen the system would not show it, and nothing would ever answer.
            result.success("cancelled")
        } else {
            memory.asked(change)
            waiting = result
            @Suppress("DEPRECATION")
            activity.startActivityForResult(intent, REQUEST)
        }
    }

    /**
     * True if the result was of a question asked here. Only the system's answer to it comes. A result
     * that comes while the app is not on screen waits for it (see [ScreenLockMemory.received]).
     */
    fun onActivityResult(request: Int, resultCode: Int, onScreen: Boolean): Boolean {
        if (request != REQUEST) return false
        val ok = resultCode == Activity.RESULT_OK
        if (waiting != null) {
            memory.received(ok, onScreen)?.let { give(it) }
        } else {
            memory.answered(ok)
        }
        return true
    }

    /** The app is on screen: its window has the focus. */
    fun onFocus() {
        memory.onScreen()?.let { give(it) }
    }

    // Late, or by a clock that went back, is a dismissal: the memory has made it one.
    private fun give(passes: Boolean) {
        val receiver = waiting ?: return
        waiting = null
        receiver.success(word(passes))
    }

    /**
     * The change of the setting that was passed after the app that asked had been destroyed, to be
     * made by the app now started; null if none. Handed out once.
     */
    fun takePassedChange(): String? = memory.takePassedChange()

    fun onStop() = memory.left()

    // That a question is unanswered, when it was asked and which setting it is about: never an answer.
    fun save(state: Bundle) {
        memory.toSave()?.let {
            state.putLong(ASKED_AT, it.askedAt)
            it.change?.let { change -> state.putString(CHANGE, change) }
        }
    }

    fun restore(state: Bundle) {
        memory.restore(
            if (state.containsKey(ASKED_AT)) {
                ScreenLockMemory.Saved(state.getLong(ASKED_AT), state.getString(CHANGE))
            } else {
                null
            },
        )
    }

    private fun word(ok: Boolean) = if (ok) "passed" else "cancelled"

    private companion object {
        // Apart from the codes of SetupDocuments and of plugins.
        const val REQUEST = 0x6174

        const val CHANGE = "appLock.change"
        const val ASKED_AT = "appLock.askedAt"
    }
}
