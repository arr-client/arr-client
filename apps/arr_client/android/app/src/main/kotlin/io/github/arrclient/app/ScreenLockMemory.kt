package io.github.arrclient.app

/**
 * What ScreenLockQuestion remembers of its question, apart from Android, so that it can be tested.
 *
 * A question is only answered in time: the system may deliver an answer long after the user typed
 * it, as when the app was left before it was started again to receive it, and an answer more than
 * [ASKED_FOR_MILLIS] after the question was asked, or that the clock puts before it, is a
 * dismissal.
 *
 * An answer is only ever held in memory. What outlives the activity ([toSave]) says that a question
 * is unanswered, when it was asked and which setting it is about, for the system's real answer to
 * the activity made again, and never that anything was passed: saved state is written before the
 * app counts as left up to Android 8, and comes back after leaving has forgotten the answer.
 */
class ScreenLockMemory(private val now: () -> Long) {
    /** What is saved: when the question was asked, and the setting it is about, if any. */
    data class Saved(val askedAt: Long, val change: String?)

    // The setting the user is changing by answering; null for a question to unlock.
    private var change: String? = null

    // When the unanswered question was asked; null if there is none.
    private var askedAt: Long? = null

    // An answer no one has received.
    private var passed: Boolean? = null

    // The system's answer for a receiver that is waiting, which is given once the app is on screen.
    private var deferred: Boolean? = null

    fun asked(change: String?) {
        forget()
        this.change = change
        askedAt = now()
    }

    /** Whether [ok], as the system's answer to the question asked, passes it. Ends the question. */
    fun answer(ok: Boolean): Boolean = (ok && inTime()).also { forget() }

    /**
     * Whether the system's answer [ok] for a receiver that waits is to be given now, as passing or
     * not; null if it is to wait for the app to be on screen.
     *
     * The system may give the answer to an app that is not on screen, and the user may have left
     * by then: the app, not told of that, would stay unlocked until the user comes back, however
     * much later. The answer is given when the app is next on screen, which is at once when the user
     * has stayed.
     */
    fun received(ok: Boolean, onScreen: Boolean): Boolean? {
        if (onScreen) return answer(ok)
        deferred = ok
        return null
    }

    /** The answer that waited for the app to be on screen, given now; null if none. */
    fun onScreen(): Boolean? {
        val ok = deferred ?: return null
        return answer(ok)
    }

    /** An answer that came with no one waiting for it. */
    fun answered(ok: Boolean) {
        passed = ok && inTime()
    }

    /** The answer no one has received, handed out once; null if there is none. */
    fun takeAnswer(): Boolean? {
        val held = passed ?: return null
        // A pass that came too late was made a dismissal on arrival; one that has lapsed since is not
        // handed out.
        if (held && !inTime()) return null
        forget()
        return held
    }

    /** The setting whose change was passed with no one waiting, handed out once; null if none. */
    fun takePassedChange(): String? {
        val made = change
        if (passed != true || made == null || !inTime()) return null
        forget()
        return made
    }

    /** An answer is for whoever stayed: it does not wait for a later visit. */
    fun left() {
        if (passed != null) forget()
    }

    fun toSave(): Saved? {
        val asked = askedAt ?: return null
        return if (passed == null) Saved(asked, change) else null
    }

    fun restore(saved: Saved?) {
        forget()
        if (saved == null) return
        change = saved.change
        askedAt = saved.askedAt
    }

    fun forget() {
        change = null
        askedAt = null
        passed = null
        deferred = null
    }

    // An unanswered question, asked not later than now and not too long ago.
    private fun inTime(): Boolean {
        val asked = askedAt ?: return false
        return now() - asked in 0..ASKED_FOR_MILLIS
    }

    companion object {
        // Long enough to type the PIN, and for the app to start again on a slow device.
        const val ASKED_FOR_MILLIS = 60_000L
    }
}
