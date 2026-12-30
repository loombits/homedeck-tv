package com.loombits.homedeck

import android.accessibilityservice.AccessibilityService
import android.content.ActivityNotFoundException
import android.content.Intent
import android.os.SystemClock
import android.view.accessibility.AccessibilityEvent

/**
 * Fire TV Home catcher (design/technical/kotlin-platform.md, security.md). The config
 * (`@xml/home_catcher_config`) limits it to window-change events from Amazon's home screen; it reads
 * no window content, filters no keys and logs nothing. When Amazon's home appears it brings HomeDeck
 * to the front, unless [CatcherGate] says no (not the home screen itself, switched off, paused for
 * Amazon home, or just launched). MainActivity treats that start as a Home press (focus back to the dock).
 */
class HomeCatcherService : AccessibilityService() {
    private lateinit var prefs: CatcherPrefs

    /** `SystemClock.elapsedRealtime()` of the last launch; in memory only, so a restart starts afresh. */
    private var lastLaunchElapsed: Long? = null

    override fun onCreate() {
        super.onCreate()
        prefs = CatcherPrefs(this)
    }

    override fun onAccessibilityEvent(event: AccessibilityEvent?) {
        if (event == null || event.eventType != AccessibilityEvent.TYPE_WINDOW_STATE_CHANGED) return
        // The config already filters by package; checked again in case a Fire OS build ignores it.
        // Only the home screen itself counts, not the launcher's search, detail or notification windows.
        if (!CatcherGate.isAmazonHome(event.packageName?.toString(), event.className?.toString())) return
        val elapsedNow = SystemClock.elapsedRealtime()
        if (!CatcherGate.shouldLaunch(System.currentTimeMillis(), prefs.enabled, prefs.pausedUntil, elapsedNow, lastLaunchElapsed)) return
        lastLaunchElapsed = elapsedNow
        val intent = Intent(this, MainActivity::class.java)
            .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_REORDER_TO_FRONT)
            .putExtra(MainActivity.EXTRA_FROM_CATCHER, true)
        try {
            startActivity(intent)
        } catch (e: ActivityNotFoundException) {
            // Nothing to do: Amazon's home simply stays on screen.
        } catch (e: SecurityException) {
            // Same: a Fire OS update blocked the start.
        }
    }

    override fun onInterrupt() = Unit

    companion object {
        const val AMAZON_LAUNCHER = CatcherGate.AMAZON_LAUNCHER
    }
}
