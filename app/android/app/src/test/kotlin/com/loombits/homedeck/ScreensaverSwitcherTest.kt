package com.loombits.homedeck

import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertNull
import org.junit.Assert.assertTrue
import org.junit.Assert.fail
import org.junit.Test

class ScreensaverSwitcherTest {
    private class FakeSettings(override var canWrite: Boolean, initial: String?) : SecureSettingsStore {
        val values = mutableMapOf<String, String>().apply { initial?.let { put(ScreensaverSwitcher.KEY, it) } }
        var writes = 0
        var refuseWrites = false

        override fun get(key: String): String? = values[key]

        override fun put(key: String, value: String) {
            if (refuseWrites) throw SecurityException("refused")
            writes++
            values[key] = value
        }

        override fun delete(key: String) {
            if (refuseWrites) throw SecurityException("refused")
            writes++
            values.remove(key)
        }
    }

    private val shieldDefault = "com.google.android.backdrop/.Backdrop"
    private var componentEnabled: Boolean? = null
    private var settingsOpened = 0

    private var componentFails = false
    private var settingsPageExists = true

    private fun switcher(settings: FakeSettings, fireTv: Boolean = false) = ScreensaverSwitcher(
        settings = settings,
        component = {
            if (componentFails) throw IllegalStateException("component")
            componentEnabled = it
        },
        opener = {
            settingsOpened++
            settingsPageExists
        },
        isFireTv = fireTv,
    )

    @Test
    fun onWithGrantSavesPreviousAndWritesOurs() {
        val settings = FakeSettings(canWrite = true, initial = shieldDefault)
        val result = switcher(settings).turnOn()
        assertEquals(ScreensaverSwitcher.Mode.SWITCHED, result.mode)
        assertEquals(shieldDefault, result.previous)
        assertEquals(ScreensaverSwitcher.OUR_COMPONENT, settings.values[ScreensaverSwitcher.KEY])
        assertEquals(true, componentEnabled)
        assertEquals(0, settingsOpened)
    }

    @Test
    fun onWithGrantDoesNotSaveOursAsPrevious() {
        val settings = FakeSettings(canWrite = true, initial = ScreensaverSwitcher.OUR_COMPONENT)
        assertNull(switcher(settings).turnOn().previous)
    }

    @Test
    fun onWithoutGrantOpensSettingsAndWritesNothing() {
        val settings = FakeSettings(canWrite = false, initial = shieldDefault)
        val result = switcher(settings).turnOn()
        assertEquals(ScreensaverSwitcher.Mode.OPENED_SETTINGS, result.mode)
        assertNull(result.previous)
        assertEquals(0, settings.writes)
        assertEquals(1, settingsOpened)
        assertEquals(true, componentEnabled)
    }

    @Test
    fun onWithoutGrantOnATvWithNoSettingsPageSaysSoAndLeavesTheComponentHidden() {
        settingsPageExists = false
        val settings = FakeSettings(canWrite = false, initial = shieldDefault)
        val result = switcher(settings).turnOn()
        assertEquals(ScreensaverSwitcher.Mode.NO_SETTINGS_PAGE, result.mode)
        assertEquals(1, settingsOpened)
        assertEquals(0, settings.writes)
        assertEquals(false, componentEnabled)
    }

    @Test
    fun offWithoutGrantOnATvWithNoSettingsPageSaysSo() {
        settingsPageExists = false
        val settings = FakeSettings(canWrite = false, initial = ScreensaverSwitcher.OUR_COMPONENT)
        val result = switcher(settings).turnOff(shieldDefault)
        assertEquals(ScreensaverSwitcher.Mode.NO_SETTINGS_PAGE, result.mode)
        assertEquals(false, componentEnabled)
    }

    @Test
    fun offRestoresPrevious() {
        val settings = FakeSettings(canWrite = true, initial = ScreensaverSwitcher.OUR_COMPONENT)
        val result = switcher(settings).turnOff(shieldDefault)
        assertEquals(ScreensaverSwitcher.Mode.SWITCHED, result.mode)
        assertEquals(shieldDefault, settings.values[ScreensaverSwitcher.KEY])
        assertEquals(false, componentEnabled)
    }

    @Test
    fun offWithEmptyPreviousDeletesTheKey() {
        val settings = FakeSettings(canWrite = true, initial = ScreensaverSwitcher.OUR_COMPONENT)
        switcher(settings).turnOff(null)
        assertFalse(settings.values.containsKey(ScreensaverSwitcher.KEY))
        assertEquals(false, componentEnabled)
    }

    @Test
    fun offWhenCurrentIsNotOursLeavesIt() {
        val other = "com.example.photos/.Dream"
        val settings = FakeSettings(canWrite = true, initial = other)
        switcher(settings).turnOff(shieldDefault)
        assertEquals(other, settings.values[ScreensaverSwitcher.KEY])
        assertEquals(0, settings.writes)
        assertEquals(false, componentEnabled)
    }

    @Test
    fun offWithoutGrantWhileOursIsActiveOpensSettingsInsteadOfClaimingItIsBack() {
        val settings = FakeSettings(canWrite = false, initial = ScreensaverSwitcher.OUR_COMPONENT)
        val result = switcher(settings).turnOff(shieldDefault)
        assertEquals(ScreensaverSwitcher.Mode.OPENED_SETTINGS, result.mode)
        assertEquals(1, settingsOpened)
        assertEquals(0, settings.writes)
        assertEquals(false, componentEnabled)
    }

    @Test
    fun offWithoutGrantWhenOursIsNotActiveJustHidesTheComponent() {
        val settings = FakeSettings(canWrite = false, initial = shieldDefault)
        val result = switcher(settings).turnOff(null)
        assertEquals(ScreensaverSwitcher.Mode.SWITCHED, result.mode)
        assertEquals(0, settingsOpened)
        assertEquals(false, componentEnabled)
    }

    @Test
    fun offHidesTheComponentEvenWhenTheWriteIsRefused() {
        val settings = FakeSettings(canWrite = true, initial = ScreensaverSwitcher.OUR_COMPONENT).apply { refuseWrites = true }
        val result = switcher(settings).turnOff(shieldDefault)
        assertEquals(ScreensaverSwitcher.Mode.OPENED_SETTINGS, result.mode)
        assertEquals(false, componentEnabled)
        assertEquals(1, settingsOpened)
    }

    @Test
    fun offWithAnInvalidPreviousClearsTheKeyInsteadOfWritingIt() {
        for (bad in listOf("", "no-slash", "a/b;rm -rf", "a/b c", "com.x/.A,,com.y/.B")) {
            val settings = FakeSettings(canWrite = true, initial = ScreensaverSwitcher.OUR_COMPONENT)
            switcher(settings).turnOff(bad)
            assertFalse(bad, settings.values.containsKey(ScreensaverSwitcher.KEY))
        }
    }

    @Test
    fun validComponentLists() {
        assertTrue(ScreensaverSwitcher.isValidComponentList("com.google.android.backdrop/.Backdrop"))
        assertTrue(ScreensaverSwitcher.isValidComponentList("com.a/com.a.Dream\$Inner,com.b/.B"))
        assertFalse(ScreensaverSwitcher.isValidComponentList("com.a/.A/extra"))
        assertFalse(ScreensaverSwitcher.isValidComponentList(" com.a/.A"))
    }

    @Test
    fun onWritesTheSettingBeforeShowingTheComponentAndRollsBackIfThatFails() {
        val settings = FakeSettings(canWrite = true, initial = shieldDefault)
        componentFails = true
        try {
            switcher(settings).turnOn()
            fail("expected the component failure to be reported")
        } catch (e: IllegalStateException) {
            // expected
        }
        assertEquals(shieldDefault, settings.values[ScreensaverSwitcher.KEY])
    }

    @Test
    fun onWithARefusedWriteOpensSettings() {
        val settings = FakeSettings(canWrite = true, initial = shieldDefault).apply { refuseWrites = true }
        val result = switcher(settings).turnOn()
        assertEquals(ScreensaverSwitcher.Mode.OPENED_SETTINGS, result.mode)
        assertEquals(true, componentEnabled)
        assertEquals(1, settingsOpened)
    }

    @Test
    fun fireTvIsUnsupportedAndChangesNothing() {
        val settings = FakeSettings(canWrite = true, initial = shieldDefault)
        assertEquals(ScreensaverSwitcher.Mode.UNSUPPORTED, switcher(settings, fireTv = true).turnOn().mode)
        assertEquals(ScreensaverSwitcher.Mode.UNSUPPORTED, switcher(settings, fireTv = true).turnOff(null).mode)
        assertEquals(0, settings.writes)
        assertNull(componentEnabled)
        assertEquals(0, settingsOpened)
    }

    @Test
    fun recognisesOurComponentInAList() {
        assertTrue(ScreensaverSwitcher.isOurs("com.other/.A,com.loombits.homedeck/.ClockDreamService"))
        assertTrue(ScreensaverSwitcher.isOurs("com.loombits.homedeck/com.loombits.homedeck.ClockDreamService"))
        assertFalse(ScreensaverSwitcher.isOurs("com.loombits.homedeckx/.Other"))
        assertFalse(ScreensaverSwitcher.isOurs(null))
    }
}
