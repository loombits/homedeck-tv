package com.loombits.homedeck

import org.junit.Assert.assertFalse
import org.junit.Assert.assertTrue
import org.junit.Test

class CatcherGateTest {
    private val now = 1_000_000L
    private val elapsed = 50_000L

    private fun launch(
        enabled: Boolean = true,
        pausedUntil: Long = 0,
        lastLaunchElapsed: Long? = null,
        wallNow: Long = now,
        elapsedNow: Long = elapsed,
    ) = CatcherGate.shouldLaunch(wallNow, enabled, pausedUntil, elapsedNow, lastLaunchElapsed)

    @Test
    fun disabledNeverLaunches() {
        assertFalse(launch(enabled = false))
    }

    @Test
    fun pausedDoesNotLaunch() {
        assertFalse(launch(pausedUntil = now + 60_000))
        assertFalse(launch(pausedUntil = now + 1))
        assertFalse(launch(pausedUntil = now + CatcherGate.AMAZON_PAUSE_MS))
    }

    @Test
    fun pauseEndsExactlyAtPausedUntil() {
        assertTrue(launch(pausedUntil = now))
    }

    @Test
    fun pauseFurtherAheadThanTwoMinutesIsIgnored() {
        // The clock was set back (for example after a reboot): the saved pause would last for hours.
        assertTrue(launch(pausedUntil = now + CatcherGate.AMAZON_PAUSE_MS + 1))
        assertTrue(launch(pausedUntil = now + 3_600_000))
    }

    @Test
    fun withinDebounceOfLastLaunchDoesNotLaunch() {
        assertFalse(launch(lastLaunchElapsed = elapsed))
        assertFalse(launch(lastLaunchElapsed = elapsed - 1_499))
    }

    @Test
    fun debounceEndsAtOneAndAHalfSeconds() {
        assertTrue(launch(lastLaunchElapsed = elapsed - 1_500))
    }

    @Test
    fun debounceUsesElapsedTimeNotTheWallClock() {
        // The wall clock jumped back an hour, but 10 s really passed: launches.
        assertTrue(launch(wallNow = now - 3_600_000, elapsedNow = elapsed, lastLaunchElapsed = elapsed - 10_000))
        // The wall clock jumped forward, but only 0.5 s really passed: still debounced.
        assertFalse(launch(wallNow = now + 3_600_000, elapsedNow = elapsed, lastLaunchElapsed = elapsed - 500))
    }

    @Test
    fun otherwiseLaunches() {
        assertTrue(launch())
        assertTrue(launch(pausedUntil = now - 120_000, lastLaunchElapsed = elapsed - 10_000))
    }

    @Test
    fun onlyAmazonsHomeScreenCounts() {
        val amazon = CatcherGate.AMAZON_LAUNCHER
        assertTrue(CatcherGate.isAmazonHome(amazon, "com.amazon.tv.launcher.ui.HomeActivity"))
        assertTrue(CatcherGate.isAmazonHome(amazon, "com.amazon.tv.launcher.ui.HomeActivity_vNext"))
        assertTrue(CatcherGate.isAmazonHome(amazon, "com.amazon.tv.launcher.something.NewHOMEScreen"))
        assertFalse(CatcherGate.isAmazonHome(amazon, "com.amazon.tv.launcher.ui.SearchResultsActivity"))
        assertFalse(CatcherGate.isAmazonHome(amazon, "com.amazon.tv.launcher.ui.DetailActivity"))
        assertFalse(CatcherGate.isAmazonHome(amazon, "com.amazon.tv.launcher.notifications.NotificationActivity"))
        assertFalse(CatcherGate.isAmazonHome(amazon, "com.amazon.tv.launcher.ui.AppLibraryActivity"))
    }

    @Test
    fun withoutAClassNameThePackageDecides() {
        assertTrue(CatcherGate.isAmazonHome(CatcherGate.AMAZON_LAUNCHER, null))
        assertTrue(CatcherGate.isAmazonHome(CatcherGate.AMAZON_LAUNCHER, ""))
        assertFalse(CatcherGate.isAmazonHome("com.other.launcher", null))
        assertFalse(CatcherGate.isAmazonHome(null, "com.amazon.tv.launcher.ui.HomeActivity"))
        assertFalse(CatcherGate.isAmazonHome("com.other", "com.other.HomeActivity"))
    }

    @Test
    fun serviceListedMatchesOnlyOurExactComponent() {
        val pkg = "com.loombits.homedeck"
        val cls = "com.loombits.homedeck.HomeCatcherService"
        assertTrue(CatcherGate.isServiceListed("com.loombits.homedeck/com.loombits.homedeck.HomeCatcherService", pkg, cls))
        assertTrue(CatcherGate.isServiceListed("com.loombits.homedeck/.HomeCatcherService", pkg, cls))
        assertTrue(CatcherGate.isServiceListed("com.other/com.other.A11y:com.loombits.homedeck/com.loombits.homedeck.HomeCatcherService", pkg, cls))
        assertFalse(CatcherGate.isServiceListed(null, pkg, cls))
        assertFalse(CatcherGate.isServiceListed("", pkg, cls))
        assertFalse(CatcherGate.isServiceListed("com.other/com.other.A11y", pkg, cls))
        assertFalse(CatcherGate.isServiceListed("com.loombits.homedeck/com.loombits.homedeck.SomethingElse", pkg, cls))
        assertFalse(CatcherGate.isServiceListed("com.evil/com.loombits.homedeck.HomeCatcherService", pkg, cls))
    }
}
