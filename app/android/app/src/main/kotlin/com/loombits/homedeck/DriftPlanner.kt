package com.loombits.homedeck

import kotlin.math.hypot
import kotlin.random.Random

/** Top-left corner of the screensaver's clock block, in pixels. */
data class Spot(val x: Float, val y: Float) {
    fun distanceTo(other: Spot): Float = hypot(x - other.x, y - other.y)
}

/**
 * Picks where the screensaver clock moves next (burn-in protection). Pure logic, unit-tested:
 * the whole block always stays inside the screen minus [margin], and each new spot is at least
 * [minMove] away from the last one when the free space allows it. A block wider or taller than
 * the safe area is centred on that axis.
 */
class DriftPlanner(private val margin: Float = 48f, private val minMove: Float = 80f) {
    fun next(current: Spot?, blockWidth: Float, blockHeight: Float, screenWidth: Float, screenHeight: Float, random: Random): Spot {
        val xs = range(blockWidth, screenWidth)
        val ys = range(blockHeight, screenHeight)
        fun pick(r: ClosedFloatingPointRange<Float>) =
            if (r.start == r.endInclusive) r.start else r.start + random.nextFloat() * (r.endInclusive - r.start)
        if (current == null) return Spot(pick(xs), pick(ys))
        repeat(ATTEMPTS) {
            val candidate = Spot(pick(xs), pick(ys))
            if (candidate.distanceTo(current) >= minMove) return candidate
        }
        // Little room: the corner of the allowed area farthest from where the block is now.
        val corners = listOf(
            Spot(xs.start, ys.start), Spot(xs.endInclusive, ys.start),
            Spot(xs.start, ys.endInclusive), Spot(xs.endInclusive, ys.endInclusive),
        )
        return corners.maxBy { it.distanceTo(current) }
    }

    /** Allowed top-left positions on one axis; a single centred value when the block does not fit. */
    private fun range(block: Float, screen: Float): ClosedFloatingPointRange<Float> {
        val low = margin
        val high = screen - margin - block
        if (high < low) {
            val centred = (screen - block) / 2f
            return centred..centred
        }
        return low..high
    }

    private companion object {
        const val ATTEMPTS = 24
    }
}
