package io.github.arrclient.app

import org.testng.Assert.assertEquals
import org.testng.Assert.assertNull
import org.testng.annotations.BeforeMethod
import org.testng.annotations.Test

class ScreenLockMemoryTest {
    private var time = 0L

    @BeforeMethod
    fun start() {
        time = 1_000
    }

    private fun memory() = ScreenLockMemory { time }

    /** As an activity made again, which has only what was saved. */
    private fun recreated(saved: String?) = memory().apply { restore(saved) }

    private fun assertHoldsNothing(memory: ScreenLockMemory) {
        assertNull(memory.takePassedChange())
        assertNull(memory.takeAnswer())
    }

    // Up to Android 8 the state is saved before the activity is stopped.
    @Test
    fun aPassSavedBeforeLeavingDoesNotComeBack() {
        for (change in listOf(null, "false:0")) {
            val memory = memory()
            memory.asked(change)
            memory.answered(true)
            val saved = memory.toSave()
            memory.left()

            assertNull(saved)
            assertHoldsNothing(memory)
            assertHoldsNothing(recreated(saved))
        }
    }

    // From Android 9 it is saved after.
    @Test
    fun aPassSavedAfterLeavingDoesNotComeBack() {
        for (change in listOf(null, "false:0")) {
            val memory = memory()
            memory.asked(change)
            memory.answered(true)
            memory.left()
            val saved = memory.toSave()

            assertNull(saved)
            assertHoldsNothing(recreated(saved))
        }
    }

    // The activity made again and given the result is itself saved and made again.
    @Test
    fun aPassReceivedByARecreatedActivityIsNotSaved() {
        val asking = memory().apply { asked("false:0") }
        val memory = recreated(asking.toSave())
        memory.answered(true)

        assertNull(memory.toSave())
        assertHoldsNothing(recreated(memory.toSave()))
    }

    @Test
    fun savedStateAloneIsNeverAPass() {
        assertHoldsNothing(recreated(null))
        assertHoldsNothing(recreated("false:0"))
    }

    @Test
    fun theRealResultOfAnUnansweredQuestionFindsItsChange() {
        val asking = memory().apply { asked("true:60") }
        val saved = asking.toSave()
        // Left under the screen that asks.
        asking.left()
        assertEquals(asking.toSave(), "true:60")

        val memory = recreated(saved)
        memory.answered(true)

        assertEquals(memory.takePassedChange(), "true:60")
        assertHoldsNothing(memory)
    }

    @Test
    fun aDismissedChangeIsNotMade() {
        val memory = recreated("false:0")
        memory.answered(false)

        assertNull(memory.takePassedChange())
        assertEquals(memory.takeAnswer(), false)
        assertNull(memory.takeAnswer())
    }

    @Test
    fun anAnswerIsHandedOutOnce() {
        val memory = memory().apply { answered(true) }

        assertEquals(memory.takeAnswer(), true)
        assertNull(memory.takeAnswer())
    }

    @Test
    fun anAnswerLapses() {
        val memory = memory().apply { answered(true) }
        time += ScreenLockMemory.HELD_FOR_MILLIS + 1
        assertNull(memory.takeAnswer())

        // The clock starts again with the device.
        memory.answered(true)
        time = 0
        assertNull(memory.takeAnswer())
    }

    @Test
    fun aNewQuestionForgetsAnEarlierAnswer() {
        val memory = memory().apply { answered(true) }
        memory.asked(null)

        assertHoldsNothing(memory)
    }
}
