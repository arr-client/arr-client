package io.github.arrclient.app

/**
 * What ScreenLockQuestion remembers of its question, apart from Android, so that it can be tested.
 *
 * An answer is only ever held in memory. What outlives the activity ([toSave]) says which setting
 * an unanswered question is about, for the system's real answer to the activity made again, and
 * never that anything was passed: saved state is written before the app counts as left up to
 * Android 8, and comes back after leaving has forgotten the answer.
 */
class ScreenLockMemory(private val now: () -> Long) {
    // The setting the user is changing by answering; null for a question to unlock.
    private var change: String? = null

    // An answer no one has received, and when it came.
    private var passed: Boolean? = null
    private var answeredAt = 0L

    fun asked(change: String?) {
        forget()
        this.change = change
    }

    /** An answer that came with no one waiting for it. */
    fun answered(ok: Boolean) {
        passed = ok
        answeredAt = now()
    }

    /** The answer no one has received, handed out once; null if there is none. */
    fun takeAnswer(): Boolean? = held()?.also { forget() }

    /** The setting whose change was passed with no one waiting, handed out once; null if none. */
    fun takePassedChange(): String? {
        val made = change
        if (held() != true || made == null) return null
        forget()
        return made
    }

    /** An answer is for whoever stayed: it does not wait for a later visit. */
    fun left() {
        if (passed != null) forget()
    }

    fun toSave(): String? = change.takeIf { passed == null }

    fun restore(saved: String?) {
        forget()
        change = saved
    }

    fun forget() {
        change = null
        passed = null
    }

    private fun held(): Boolean? = passed?.takeIf { now() - answeredAt in 0..HELD_FOR_MILLIS }

    companion object {
        // Long enough for the app to start again on a slow device.
        const val HELD_FOR_MILLIS = 60_000L
    }
}
