package com.loombits.homedeck

import org.junit.Assert.assertEquals
import org.junit.Assert.assertTrue
import org.junit.Test

class ImageSamplingTest {
    private fun assertBounded(width: Int, height: Int, fitWidth: Int, fitHeight: Int) {
        val s = ImageSampling.sampleSize(width, height, fitWidth, fitHeight)
        assertTrue("width ${width / s} under 2x box", width / s < 2 * fitWidth)
        assertTrue("height ${height / s} under 2x box", height / s < 2 * fitHeight)
    }

    @Test
    fun panoramaIsShrunkUntilItsLongSideFits() {
        // 40000 x 1080 into 1920 x 1080: 16 gives 2500 x 67 (was 1, a full-size decode).
        assertEquals(16, ImageSampling.sampleSize(40_000, 1_080, 1_920, 1_080))
        assertBounded(40_000, 1_080, 1_920, 1_080)
    }

    @Test
    fun tallPictureIsShrunkUntilItsLongSideFits() {
        // 1080 x 40000 into 1920 x 1080: 32 gives 33 x 1250.
        assertEquals(32, ImageSampling.sampleSize(1_080, 40_000, 1_920, 1_080))
        assertBounded(1_080, 40_000, 1_920, 1_080)
    }

    @Test
    fun smallPictureIsNotSampled() {
        assertEquals(1, ImageSampling.sampleSize(640, 480, 1_920, 1_080))
    }

    @Test
    fun exactAndDoubleSizes() {
        assertEquals(1, ImageSampling.sampleSize(1_920, 1_080, 1_920, 1_080))
        assertEquals(2, ImageSampling.sampleSize(3_840, 2_160, 1_920, 1_080))
        // Just under double: halving would make it smaller than the box on both sides.
        assertEquals(1, ImageSampling.sampleSize(3_839, 2_159, 1_920, 1_080))
    }

    @Test
    fun bigPhotoKeepsAtLeastBoxSizeOnOneSide() {
        val s = ImageSampling.sampleSize(8_000, 6_000, 1_920, 1_080)
        assertEquals(4, s)
        assertTrue(8_000 / s >= 1_920 || 6_000 / s >= 1_080)
        assertBounded(8_000, 6_000, 1_920, 1_080)
    }

    @Test
    fun nonsenseSizesGiveOne() {
        assertEquals(1, ImageSampling.sampleSize(0, 100, 1_920, 1_080))
        assertEquals(1, ImageSampling.sampleSize(100, 100, 0, 1_080))
    }

    @Test
    fun coverKeepsBothSidesAtLeastTheScreen() {
        assertEquals(1, ImageSampling.coverSampleSize(1_920, 1_080, 1_920, 1_080))
        assertEquals(2, ImageSampling.coverSampleSize(3_840, 2_160, 1_920, 1_080))
        // Wide picture: halving would make it shorter than the screen.
        assertEquals(1, ImageSampling.coverSampleSize(8_000, 1_500, 1_920, 1_080))
        assertEquals(1, ImageSampling.coverSampleSize(640, 480, 1_920, 1_080))
    }
}
