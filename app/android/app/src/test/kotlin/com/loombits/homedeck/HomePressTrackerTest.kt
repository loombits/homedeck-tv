package com.loombits.homedeck

import org.junit.Assert.assertFalse
import org.junit.Assert.assertTrue
import org.junit.Test

class HomePressTrackerTest {
    @Test
    fun homeWhileOnScreenIsAHomePressEvenThoughTheActivityWasPaused() {
        val tracker = HomePressTracker()
        tracker.onResume()
        // Android pauses HomeDeck, then delivers the HOME intent: no stop in between.
        assertTrue(tracker.isHomePress(isHomeIntent = true))
    }

    @Test
    fun comingBackFromAnotherAppIsNotAHomePress() {
        val tracker = HomePressTracker()
        tracker.onResume()
        tracker.onStop() // another app covered HomeDeck
        assertFalse(tracker.isHomePress(isHomeIntent = true))
        tracker.onResume()
        assertTrue(tracker.isHomePress(isHomeIntent = true))
    }

    @Test
    fun anIntentWithoutTheHomeCategoryIsNeverAHomePress() {
        val tracker = HomePressTracker()
        tracker.onResume()
        assertFalse(tracker.isHomePress(isHomeIntent = false))
    }
}
