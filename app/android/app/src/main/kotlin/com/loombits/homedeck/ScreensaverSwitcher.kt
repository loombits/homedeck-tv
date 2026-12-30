package com.loombits.homedeck

/** The system's secure settings, narrowed to what the switcher needs (faked in unit tests). */
interface SecureSettingsStore {
    /** True when HomeDeck holds WRITE_SECURE_SETTINGS (granted by setup-shield.ps1). */
    val canWrite: Boolean

    fun get(key: String): String?

    fun put(key: String, value: String)

    /** Removes the value so the TV falls back to its own default. */
    fun delete(key: String)
}

/** Shows or hides HomeDeck Clock in the system screensaver list (the DreamService component). */
fun interface DreamComponent {
    fun setEnabled(enabled: Boolean)
}

/** Opens the TV's own Screen saver settings page. */
fun interface DreamSettingsOpener {
    fun open(): Boolean
}

/**
 * Turns the HomeDeck clock screensaver on and off (design/technical/screensaver.md). Pure decisions:
 * all Android calls go through the three small interfaces, so this is unit-tested on the JVM.
 * Only `screensaver_components` is ever written; `screensaver_enabled` is never touched.
 */
class ScreensaverSwitcher(
    private val settings: SecureSettingsStore,
    private val component: DreamComponent,
    private val opener: DreamSettingsOpener,
    private val isFireTv: Boolean,
) {
    enum class Mode(val wire: String) {
        SWITCHED("switched"),
        OPENED_SETTINGS("openedSettings"),
        UNSUPPORTED("unsupported"),

        /** The settings page was needed but this TV has none HomeDeck can open (Google TV). */
        NO_SETTINGS_PAGE("noSettingsPage"),
    }

    /** [previous] is set only when turning on switched directly and another screensaver was active. */
    data class Result(val mode: Mode, val previous: String? = null)

    /** With the permission: becomes the active screensaver and returns the one it replaced. Without it
     *  (or when the write is refused): shows up in the system list and the system settings page opens
     *  so the user can pick it. The setting is written before the component is shown, and put back if
     *  showing the component fails. */
    fun turnOn(): Result {
        if (isFireTv) return Result(Mode.UNSUPPORTED)
        if (!settings.canWrite) return openSettingsToPick()
        val current = settings.get(KEY)
        try {
            settings.put(KEY, OUR_COMPONENT)
        } catch (e: RuntimeException) {
            return openSettingsToPick()
        }
        try {
            component.setEnabled(true)
        } catch (e: RuntimeException) {
            runCatching { if (current == null) settings.delete(KEY) else settings.put(KEY, current) }
            throw e
        }
        return Result(Mode.SWITCHED, current?.takeUnless { it.isBlank() || isOurs(it) })
    }

    private fun openSettingsToPick(): Result {
        component.setEnabled(true)
        if (opener.open()) return Result(Mode.OPENED_SETTINGS)
        // Nowhere to pick it: take it out of the list again rather than leave it half on.
        component.setEnabled(false)
        return Result(Mode.NO_SETTINGS_PAGE)
    }

    /**
     * Puts [previous] back if ours is active (or clears the value when there was none or it is not a
     * valid component list), then leaves the system list; the component is hidden even when the write
     * fails. A screensaver the user picked meanwhile is left alone. When ours is active but could not
     * be replaced (no permission, or the write was refused) the system settings page opens so the user
     * picks another one, and the result says so instead of claiming the old one is back.
     */
    fun turnOff(previous: String?): Result {
        if (isFireTv) return Result(Mode.UNSUPPORTED)
        val oursActive = isOurs(settings.get(KEY))
        var replaced = !oursActive
        try {
            if (oursActive && settings.canWrite) {
                if (previous == null || !isValidComponentList(previous)) settings.delete(KEY) else settings.put(KEY, previous)
                replaced = true
            }
        } catch (e: RuntimeException) {
            replaced = false
        } finally {
            component.setEnabled(false)
        }
        if (replaced) return Result(Mode.SWITCHED)
        return Result(if (opener.open()) Mode.OPENED_SETTINGS else Mode.NO_SETTINGS_PAGE)
    }

    companion object {
        const val KEY = "screensaver_components"
        const val PACKAGE = "com.loombits.homedeck"
        const val OUR_COMPONENT = "$PACKAGE/.ClockDreamService"

        /** The setting may hold a comma-separated list of flattened component names. */
        fun isOurs(value: String?): Boolean =
            value != null && value.split(',').any { it.trim().startsWith("$PACKAGE/") }

        private val COMPONENT = Regex("""^[\w.$]+/[\w.$]+$""")

        /** A flattened component name (`package/class`), or a comma-separated list of them, nothing else. */
        fun isValidComponentList(value: String): Boolean =
            value.isNotEmpty() && value.split(',').all { COMPONENT.matches(it) }
    }
}
