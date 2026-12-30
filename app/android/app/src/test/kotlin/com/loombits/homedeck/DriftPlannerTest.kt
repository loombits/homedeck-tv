package com.loombits.homedeck

import org.junit.Assert.assertEquals
import org.junit.Assert.assertTrue
import org.junit.Test
import kotlin.random.Random

class DriftPlannerTest {
    private val planner = DriftPlanner(margin = 48f, minMove = 80f)

    private fun assertInside(spot: Spot, block: Pair<Float, Float>, screen: Pair<Float, Float>) {
        assertTrue("left $spot", spot.x >= 48f - 0.01f)
        assertTrue("top $spot", spot.y >= 48f - 0.01f)
        assertTrue("right $spot", spot.x + block.first <= screen.first - 48f + 0.01f)
        assertTrue("bottom $spot", spot.y + block.second <= screen.second - 48f + 0.01f)
    }

    @Test
    fun alwaysInsideTheSafeMarginForManySeedsAndScreens() {
        val screens = listOf(1920f to 1080f, 1280f to 720f, 3840f to 2160f, 960f to 540f)
        val blocks = listOf(600f to 300f, 400f to 200f, 800f to 400f)
        for (seed in 0 until 200) {
            val random = Random(seed)
            for (screen in screens) for (block in blocks) {
                if (block.first > screen.first - 96f || block.second > screen.second - 96f) continue
                var spot: Spot? = null
                repeat(5) {
                    val next = planner.next(spot, block.first, block.second, screen.first, screen.second, random)
                    assertInside(next, block, screen)
                    spot = next
                }
            }
        }
    }

    @Test
    fun movesAtLeast80PixelsEachTime() {
        val random = Random(42)
        var spot = planner.next(null, 600f, 300f, 1920f, 1080f, random)
        repeat(500) {
            val next = planner.next(spot, 600f, 300f, 1920f, 1080f, random)
            assertTrue("moved ${next.distanceTo(spot)}", next.distanceTo(spot) >= 80f)
            spot = next
        }
    }

    @Test
    fun smallFreeSpaceStillMovesToTheFarthestCorner() {
        // Only 60 x 40 px of free room: random spots never move 80 px, so the farthest corner is used.
        val start = Spot(48f, 48f)
        val next = planner.next(start, 1920f - 96f - 60f, 1080f - 96f - 40f, 1920f, 1080f, Random(1))
        assertEquals(Spot(108f, 88f), next)
    }

    @Test
    fun blockLargerThanTheScreenIsCentred() {
        val next = planner.next(null, 2000f, 1200f, 1920f, 1080f, Random(3))
        assertEquals(-40f, next.x, 0.01f)
        assertEquals(-60f, next.y, 0.01f)
    }

    @Test
    fun blockWiderThanTheSafeAreaIsCentredOnlySideways() {
        val random = Random(9)
        repeat(50) {
            val next = planner.next(null, 1900f, 300f, 1920f, 1080f, random)
            assertEquals(10f, next.x, 0.01f)
            assertTrue(next.y >= 48f && next.y + 300f <= 1080f - 48f)
        }
    }
}
