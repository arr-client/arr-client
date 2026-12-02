package io.github.arrclient.app

import org.testng.Assert.assertFalse
import org.testng.Assert.assertTrue
import org.testng.annotations.Test

class OnScreenTest {
    @Test
    fun resumedAndFocusedIsOnScreen() {
        val screen = OnScreen()
        assertFalse(screen.value)
        assertFalse(screen.resumed(true))
        assertTrue(screen.focused(true))
        assertFalse(screen.focused(false))
        assertTrue(screen.focused(true))
        assertFalse(screen.resumed(false))
    }

    @Test
    fun focusFirstIsOnScreenOnceResumed() {
        val screen = OnScreen()
        assertFalse(screen.focused(true))
        assertTrue(screen.resumed(true))
    }

    // The system resumed the app to give it an answer, paused it again, and then the focus came.
    @Test
    fun focusAfterTheAppWasPausedAgainIsNotOnScreen() {
        val screen = OnScreen()
        assertFalse(screen.resumed(true))
        assertFalse(screen.resumed(false))
        assertFalse(screen.focused(true))
        assertFalse(screen.value)
    }

    @Test
    fun resumedWithoutTheFocusIsNotOnScreen() {
        val screen = OnScreen()
        assertFalse(screen.resumed(true))
        assertFalse(screen.value)
    }
}
