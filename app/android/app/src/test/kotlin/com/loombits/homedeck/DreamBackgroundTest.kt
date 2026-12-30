package com.loombits.homedeck

import org.junit.Assert.assertEquals
import org.junit.Test

class DreamBackgroundTest {
    @Test
    fun readsTheStoredChoice() {
        assertEquals(DreamBackground.SKY, DreamBackground.of("sky"))
        assertEquals(DreamBackground.SOLID, DreamBackground.of("solid"))
    }

    @Test
    fun oldBlackReadsAsSolidAndWallpaperAsSky() {
        assertEquals(DreamBackground.SOLID, DreamBackground.of("black"))
        assertEquals(DreamBackground.SKY, DreamBackground.of("wallpaper"))
    }

    @Test
    fun missingOrUnknownIsTheAnimation() {
        assertEquals(DreamBackground.SKY, DreamBackground.of(null))
        assertEquals(DreamBackground.SKY, DreamBackground.of(""))
        assertEquals(DreamBackground.SKY, DreamBackground.of("Sky"))
    }
}
