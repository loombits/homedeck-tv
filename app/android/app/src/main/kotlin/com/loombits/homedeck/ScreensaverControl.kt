package com.loombits.homedeck

import android.Manifest
import android.app.Activity
import android.content.ActivityNotFoundException
import android.content.ComponentName
import android.content.Intent
import android.content.pm.PackageManager
import android.provider.Settings

/**
 * Android side of the Shield screensaver switch: wires [ScreensaverSwitcher] to the real secure
 * settings, the component state and the system settings page, and answers `screensaverStatus`.
 */
class ScreensaverControl(private val activity: Activity, private val isFireTv: () -> Boolean) {
    private val component = ComponentName(activity, ClockDreamService::class.java)
    private val resolver = activity.contentResolver

    private val secureSettings = object : SecureSettingsStore {
        override val canWrite: Boolean
            get() = activity.checkSelfPermission(Manifest.permission.WRITE_SECURE_SETTINGS) == PackageManager.PERMISSION_GRANTED

        override fun get(key: String): String? = Settings.Secure.getString(resolver, key)

        override fun put(key: String, value: String) {
            Settings.Secure.putString(resolver, key, value)
        }

        // Apps cannot remove a secure setting row; a null value reads back as "not set", so the
        // Shield uses its own default screensaver (the same effect as `settings delete`).
        override fun delete(key: String) {
            Settings.Secure.putString(resolver, key, null)
        }
    }

    private fun switcher() = ScreensaverSwitcher(
        settings = secureSettings,
        component = { enabled ->
            val state = if (enabled) PackageManager.COMPONENT_ENABLED_STATE_ENABLED else PackageManager.COMPONENT_ENABLED_STATE_DISABLED
            activity.packageManager.setComponentEnabledSetting(component, state, PackageManager.DONT_KILL_APP)
        },
        opener = ::openDreamSettings,
        isFireTv = isFireTv(),
    )

    private fun openDreamSettings(): Boolean = try {
        activity.startActivity(Intent(Settings.ACTION_DREAM_SETTINGS))
        true
    } catch (e: ActivityNotFoundException) {
        false
    }

    fun status(): Map<String, Boolean> = mapOf(
        "componentEnabled" to (activity.packageManager.getComponentEnabledSetting(component) == PackageManager.COMPONENT_ENABLED_STATE_ENABLED),
        "isActive" to ScreensaverSwitcher.isOurs(secureSettings.get(ScreensaverSwitcher.KEY)),
        "canSwitch" to secureSettings.canWrite,
    )

    fun setEnabled(enabled: Boolean, previous: String?): Map<String, String?> {
        val result = try {
            if (enabled) switcher().turnOn() else switcher().turnOff(previous)
        } catch (e: SecurityException) {
            // Refused part-way (the switcher already handles a refused settings write): let the user
            // pick in the settings page rather than claim a change that may not have happened.
            val opened = openDreamSettings()
            ScreensaverSwitcher.Result(
                if (opened) ScreensaverSwitcher.Mode.OPENED_SETTINGS else ScreensaverSwitcher.Mode.NO_SETTINGS_PAGE,
            )
        }
        return mapOf("mode" to result.mode.wire, "previous" to result.previous)
    }
}
