package io.github.arrclient.app

/**
 * Whether the app is on screen and can be used: resumed, and with the window focus.
 *
 * The system also resumes an activity for a moment, to give it an answer, and the focus may reach
 * it after it has been paused again: neither alone is on screen.
 */
class OnScreen {
    private var resumed = false
    private var focused = false

    val value: Boolean
        get() = resumed && focused

    /** Returns whether the app is on screen now. */
    fun resumed(resumed: Boolean): Boolean {
        this.resumed = resumed
        return value
    }

    /** Returns whether the app is on screen now. */
    fun focused(focused: Boolean): Boolean {
        this.focused = focused
        return value
    }
}
