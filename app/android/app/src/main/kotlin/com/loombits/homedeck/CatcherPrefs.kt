package com.loombits.homedeck

import android.content.Context
import android.provider.Settings

/**
 * Fire TV Home catcher state in private `SharedPreferences("catcher")`. The source of truth for
 * [HomeCatcherService]; Dart only mirrors `enabled` for display and changes it through the channel.
 */
class CatcherPrefs(context: Context) {
    private val appContext = context.applicationContext
    private val prefs = appContext.getSharedPreferences("catcher", Context.MODE_PRIVATE)

    var enabled: Boolean
        get() = prefs.getBoolean("enabled", true)
        set(value) = prefs.edit().putBoolean("enabled", value).apply()

    /** Epoch ms until which the catcher stays quiet (Settings → Amazon home). [CatcherGate] ignores a
     *  value further ahead than the 2-minute pause, so a clock set back after a reboot cannot silence it. */
    var pausedUntil: Long
        get() = prefs.getLong("pausedUntil", 0)
        set(value) = prefs.edit().putLong("pausedUntil", value).apply()

    /** `notSetUp` until setup-firetv.ps1 has switched our accessibility service on; then `on` / `off`. */
    fun status(): String {
        val services = Settings.Secure.getString(appContext.contentResolver, Settings.Secure.ENABLED_ACCESSIBILITY_SERVICES)
        val setUp = CatcherGate.isServiceListed(services, appContext.packageName, HomeCatcherService::class.java.name)
        return when {
            !setUp -> "notSetUp"
            enabled -> "on"
            else -> "off"
        }
    }

    companion object {
        const val AMAZON_PAUSE_MS = CatcherGate.AMAZON_PAUSE_MS
    }
}
