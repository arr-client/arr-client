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

    // The setting the user was changing by answering, if any; saved with the activity.
    private var change: String? = null

    // An answer no one has received, and when it came.
    private var passed: Boolean? = null
    private var answeredAt = 0L

    /** Asks, unless there is an answer to a question to unlock that no one has received. */
    fun ask(title: String, text: String, change: String?, onScreen: Boolean, result: MethodChannel.Result) {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.R) {
            result.success("system")
            return
        }
        if (change == null) {
            held()?.let {
                forget()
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
            forget()
            this.change = change
            waiting = result
            @Suppress("DEPRECATION")
            activity.startActivityForResult(intent, REQUEST)
        }
    }

    /** True if the result was of a question asked here. Only the system's answer to it comes. */
    fun onActivityResult(request: Int, resultCode: Int): Boolean {
        if (request != REQUEST) return false
        val ok = resultCode == Activity.RESULT_OK
        val receiver = waiting
        if (receiver != null) {
            forget()
            receiver.success(word(ok))
        } else {
            passed = ok
            answeredAt = SystemClock.elapsedRealtime()
        }
        return true
    }

    /**
     * The change of the setting that was passed after the app that asked had been destroyed, to be
     * made by the app now started; null if none. Handed out once.
     */
    fun takePassedChange(): String? {
        val made = change
        if (held() != true || made == null) return null
        forget()
        return made
    }

    /** An answer is for whoever stayed: it does not wait for a later visit. */
    fun onStop() {
        if (passed != null) forget()
    }

    fun save(state: Bundle) {
        change?.let { state.putString(CHANGE, it) }
        passed?.let {
            state.putBoolean(PASSED, it)
            state.putLong(ANSWERED_AT, answeredAt)
        }
    }

    fun restore(state: Bundle) {
        change = state.getString(CHANGE)
        if (state.containsKey(PASSED)) {
            passed = state.getBoolean(PASSED)
            answeredAt = state.getLong(ANSWERED_AT)
        }
    }

    private fun held(): Boolean? =
        passed?.takeIf { SystemClock.elapsedRealtime() - answeredAt in 0..HELD_FOR_MILLIS }

    private fun forget() {
        waiting = null
        change = null
        passed = null
    }

    private fun word(ok: Boolean) = if (ok) "passed" else "cancelled"

    private companion object {
        // Apart from the codes of SetupDocuments and of plugins.
        const val REQUEST = 0x6174

        // Long enough for the app to start again on a slow device.
        const val HELD_FOR_MILLIS = 60_000L

        const val CHANGE = "appLock.change"
        const val PASSED = "appLock.passed"
        const val ANSWERED_AT = "appLock.answeredAt"
    }
}
