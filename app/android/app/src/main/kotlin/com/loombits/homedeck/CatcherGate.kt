package com.loombits.homedeck

/**
 * Pure decisions for the Fire TV Home catcher (design/technical/kotlin-platform.md), kept free of
 * Android types so they run as plain JVM unit tests.
 */
object CatcherGate {
    /** Two Amazon-home events closer together than this open HomeDeck only once. */
    const val DEBOUNCE_MS = 1_500L

    /** How long Settings -> Amazon home keeps the catcher quiet. */
    const val AMAZON_PAUSE_MS = 120_000L

    const val AMAZON_LAUNCHER = "com.amazon.tv.launcher"

    /**
     * Amazon home-screen activities. `HomeActivity_vNext` is what a Fire TV Stick 4K Max on
     * Fire OS 8 shows; check others with `adb shell dumpsys activity activities`. Any class name containing "Home" also counts.
     */
    val AMAZON_HOME_CLASSES = setOf(
        "com.amazon.tv.launcher.ui.HomeActivity",
        "com.amazon.tv.launcher.ui.HomeActivity_vNext",
    )

    /**
     * Whether a window-change event from [packageName] / [className] is Amazon's home screen itself,
     * not one of the launcher's other windows (voice search results, detail pages, notifications, the
     * app library). Without a class name (some Fire OS builds leave it out) the package alone decides.
     */
    fun isAmazonHome(packageName: String?, className: String?): Boolean {
        if (packageName != AMAZON_LAUNCHER) return false
        if (className.isNullOrEmpty()) return true
        return className in AMAZON_HOME_CLASSES || className.contains("Home", ignoreCase = true)
    }

    /**
     * Open HomeDeck when catching is on, the Amazon-home pause is over and the last launch is not too
     * recent. [wallNow] / [pausedUntil] are wall-clock ms (the pause survives a restart); a pause more
     * than [AMAZON_PAUSE_MS] ahead can only come from a clock that was set back since (for example
     * after a reboot), so it is ignored. [elapsedNow] / [lastLaunchElapsed] are
     * `SystemClock.elapsedRealtime()` ms, which never jump; [lastLaunchElapsed] is null before the first launch.
     */
    fun shouldLaunch(wallNow: Long, enabled: Boolean, pausedUntil: Long, elapsedNow: Long, lastLaunchElapsed: Long?): Boolean =
        enabled && !isPaused(wallNow, pausedUntil) &&
            (lastLaunchElapsed == null || elapsedNow - lastLaunchElapsed >= DEBOUNCE_MS)

    /** The Amazon-home pause is running: [pausedUntil] is ahead, but by no more than the pause itself. */
    fun isPaused(wallNow: Long, pausedUntil: Long): Boolean =
        pausedUntil > wallNow && pausedUntil - wallNow <= AMAZON_PAUSE_MS

    /**
     * Whether `Settings.Secure.ENABLED_ACCESSIBILITY_SERVICES` ([services], colon-separated) lists the
     * exact component [packageName]/[className]. Android stores either the full class name or the
     * short `.Name` form, so both are accepted; other services in the list are ignored.
     */
    fun isServiceListed(services: String?, packageName: String, className: String): Boolean =
        services.orEmpty().split(':').any { entry ->
            val parts = entry.trim().split('/')
            if (parts.size != 2 || parts[0] != packageName) return@any false
            val cls = if (parts[1].startsWith('.')) packageName + parts[1] else parts[1]
            cls == className
        }
}
