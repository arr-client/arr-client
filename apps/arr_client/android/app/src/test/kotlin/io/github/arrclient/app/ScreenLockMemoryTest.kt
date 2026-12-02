package io.github.arrclient.app

import org.testng.Assert.assertEquals
import org.testng.Assert.assertFalse
import org.testng.Assert.assertNull
import org.testng.Assert.assertTrue
import org.testng.annotations.BeforeMethod
import org.testng.annotations.Test

class ScreenLockMemoryTest {
    private var time = 0L

    @BeforeMethod
    fun start() {
        time = 1_000_000
    }

    private val bound = ScreenLockMemory.ASKED_FOR_MILLIS

    private fun memory() = ScreenLockMemory { time }

    /** As an activity made again, which has only what was saved. */
    private fun recreated(saved: ScreenLockMemory.Saved?) = memory().apply { restore(saved) }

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
        for (change in listOf(null, "false:0")) {
            val asking = memory().apply { asked(change) }
            val memory = recreated(asking.toSave())
            memory.answered(true)

            assertNull(memory.toSave())
            assertHoldsNothing(recreated(memory.toSave()))
        }
    }

    @Test
    fun anUnansweredQuestionIsSavedWithWhenItWasAsked() {
        for (change in listOf(null, "true:60")) {
            val asking = memory().apply { asked(change) }
            assertEquals(asking.toSave(), ScreenLockMemory.Saved(time, change))
            // Left under the screen that asks.
            asking.left()
            assertEquals(asking.toSave(), ScreenLockMemory.Saved(time, change))
        }
        assertNull(memory().toSave())
    }

    @Test
    fun theRealResultOfAnUnansweredQuestionFindsItsChange() {
        val asking = memory().apply { asked("true:60") }
        val memory = recreated(asking.toSave())
        time += 5_000
        memory.answered(true)

        assertEquals(memory.takePassedChange(), "true:60")
        assertHoldsNothing(memory)
    }

    @Test
    fun theRealResultOfAnUnansweredQuestionToUnlockIsHandedOut() {
        val asking = memory().apply { asked(null) }
        val memory = recreated(asking.toSave())
        time += 5_000
        memory.answered(true)

        assertNull(memory.takePassedChange())
        assertEquals(memory.takeAnswer(), true)
        assertNull(memory.takeAnswer())
    }

    @Test
    fun savedStateAloneIsNeverAPass() {
        assertHoldsNothing(recreated(null))
        assertHoldsNothing(recreated(ScreenLockMemory.Saved(time, null)))
        assertHoldsNothing(recreated(ScreenLockMemory.Saved(time, "false:0")))
    }

    @Test
    fun aDismissedChangeIsNotMade() {
        val memory = recreated(ScreenLockMemory.Saved(time, "false:0"))
        memory.answered(false)

        assertNull(memory.takePassedChange())
        assertEquals(memory.takeAnswer(), false)
        assertNull(memory.takeAnswer())
    }

    // The system may deliver an answer long after it was typed: when the app was left before it was
    // started again to receive it.
    @Test
    fun aWaitingReceiverIsAnsweredOnlyInTime() {
        for (change in listOf(null, "false:0")) {
            val inTime = memory().apply { asked(change) }
            time += bound
            assertTrue(inTime.answer(true))

            val late = memory().apply { asked(change) }
            time += bound + 1
            assertFalse(late.answer(true))
            assertHoldsNothing(late)

            val dismissed = memory().apply { asked(change) }
            assertFalse(dismissed.answer(false))
        }
    }

    @Test
    fun aPassDeliveredToARecreatedActivityTooLateIsADismissal() {
        for (change in listOf(null, "false:0")) {
            val asking = memory().apply { asked(change) }
            val saved = asking.toSave()
            time += bound + 1
            val memory = recreated(saved)
            memory.answered(true)

            assertNull(memory.takePassedChange())
            // Handed out as a dismissal, not as a reason to ask again.
            assertEquals(memory.takeAnswer(), false)
        }
    }

    @Test
    fun aHeldPassLapsesFromWhenTheQuestionWasAsked() {
        val asking = memory().apply { asked(null) }
        val memory = recreated(asking.toSave())
        time += bound - 1_000
        memory.answered(true)
        // The answer came in time, but is taken after the question lapsed.
        time += 2_000

        assertNull(memory.takeAnswer())
    }

    @Test
    fun aPassHeldInTimeIsTakenInTime() {
        val change = memory().apply { asked("false:0") }
        val memory = recreated(change.toSave())
        time += bound - 1_000
        memory.answered(true)
        time += 500

        assertEquals(memory.takePassedChange(), "false:0")
    }

    // The system gave the answer to an app that is not on screen, which the user may have left
    // meanwhile: it is given when the app is next on screen.
    @Test
    fun anAnswerToAnAppNotOnScreenWaitsForIt() {
        for (change in listOf(null, "false:0")) {
            val memory = memory().apply { asked(change) }
            time += 1_000

            assertNull(memory.received(true, onScreen = false))
            assertNull(memory.received(true, onScreen = false))
            assertEquals(memory.onScreen(), true)
            assertNull(memory.onScreen())
        }
    }

    @Test
    fun anAnswerThatWaitedTooLongForTheAppIsADismissal() {
        for (change in listOf(null, "false:0")) {
            val memory = memory().apply { asked(change) }
            time += 1_000
            assertNull(memory.received(true, onScreen = false))
            time += bound

            assertEquals(memory.onScreen(), false)
            assertHoldsNothing(memory)
        }
    }

    @Test
    fun aDismissalWaitsForTheAppToo() {
        val memory = memory().apply { asked(null) }

        assertNull(memory.received(false, onScreen = false))
        assertEquals(memory.onScreen(), false)
    }

    @Test
    fun anAnswerToAnAppOnScreenIsGivenAtOnce() {
        val memory = memory().apply { asked(null) }
        time += 1_000

        assertEquals(memory.received(true, onScreen = true), true)
        assertNull(memory.onScreen())

        memory.asked(null)
        time += bound + 1
        assertEquals(memory.received(true, onScreen = true), false)
    }

    @Test
    fun aNewQuestionForgetsAnAnswerThatWaited() {
        val memory = memory().apply { asked(null) }
        memory.received(true, onScreen = false)
        memory.asked(null)

        assertNull(memory.onScreen())
    }

    @Test
    fun aHeldPassedChangeLapsesToo() {
        val asking = memory().apply { asked("false:0") }
        val memory = recreated(asking.toSave())
        time += bound - 1_000
        memory.answered(true)
        time += 2_000

        assertNull(memory.takePassedChange())
    }

    @Test
    fun aClockThatWentBackIsNoPass() {
        // The device started again: the saved time is from before and may be in the future.
        for (change in listOf(null, "false:0")) {
            val saved = ScreenLockMemory.Saved(time + 10_000, change)

            val waiting = recreated(saved)
            assertFalse(waiting.answer(true))

            val held = recreated(saved)
            held.answered(true)
            assertNull(held.takePassedChange())
            assertEquals(held.takeAnswer(), false)
        }
    }

    @Test
    fun anAnswerToNoQuestionIsNoPass() {
        val memory = memory()
        memory.answered(true)

        assertNull(memory.takePassedChange())
        assertEquals(memory.takeAnswer(), false)
        assertFalse(memory.answer(true))
    }

    @Test
    fun anAnswerIsHandedOutOnce() {
        val memory = memory().apply { asked(null) }
        memory.answered(true)

        assertEquals(memory.takeAnswer(), true)
        assertNull(memory.takeAnswer())
    }

    @Test
    fun aNewQuestionForgetsAnEarlierAnswer() {
        val memory = memory().apply { asked(null) }
        memory.answered(true)
        memory.asked(null)

        assertHoldsNothing(memory)
    }
}
