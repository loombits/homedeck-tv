package com.loombits.homedeck

import android.animation.ValueAnimator
import android.annotation.SuppressLint
import android.content.Context
import android.graphics.Canvas
import android.graphics.Color
import android.graphics.Paint
import android.graphics.Typeface
import android.view.View
import android.view.animation.AccelerateDecelerateInterpolator
import java.text.SimpleDateFormat
import java.util.Date
import java.util.Locale
import kotlin.math.max
import kotlin.math.sin
import kotlin.random.Random

/**
 * The screensaver picture: background (plain black for Solid background; nothing with the Animation, the
 * weather sky the Flutter view under this one draws), big 12-hour clock, the date (if on) and the weather (if on and
 * a reading exists), right-aligned in one block. Over the sky the block is all white with a soft text
 * shadow on a dark panel of its own (55% black), so it stays readable on a bright daytime sky. Redraws once per
 * minute, exactly on the minute, and then moves the block to a new spot chosen by [DriftPlanner],
 * gliding there over 2 s with a gentle fade, so nothing stays on the same pixels.
 */
@SuppressLint("ViewConstructor")
class ClockDreamView(context: Context, private val data: DreamData) : View(context) {
    private val planner = DriftPlanner()
    private val timeFormat = SimpleDateFormat("h:mm a", Locale.ENGLISH)
    private val dateFormat = SimpleDateFormat("EEE, d MMM", Locale.ENGLISH)
    private val overSky = data.background == DreamBackground.SKY

    // Over the sky every line is white on the dark panel (1.5.3: the grey date and weather were faint over
    // the bright Christmas village); on plain black the date and weather stay the softer grey.
    private val lineColour = if (overSky) Color.WHITE else SECONDARY
    private val timePaint = textPaint(font("Inter-SemiBold.ttf", Typeface.DEFAULT_BOLD), Color.WHITE)
    private val linePaint = textPaint(font("Inter-Medium.ttf", Typeface.DEFAULT), lineColour)
    private val iconPaint = Paint(Paint.ANTI_ALIAS_FLAG).apply { color = lineColour }
    private val scrimPaint = Paint(Paint.ANTI_ALIAS_FLAG).apply { color = Color.BLACK }

    private var position: Spot? = null
    private var progress = 1f
    private var animator: ValueAnimator? = null

    private val tick = object : Runnable {
        override fun run() {
            moveBlock()
            invalidate()
            scheduleTick(this)
        }
    }

    override fun onAttachedToWindow() {
        super.onAttachedToWindow()
        scheduleTick(tick)
    }

    override fun onDetachedFromWindow() {
        removeCallbacks(tick)
        animator?.cancel()
        super.onDetachedFromWindow()
    }

    override fun onSizeChanged(w: Int, h: Int, oldw: Int, oldh: Int) {
        super.onSizeChanged(w, h, oldw, oldh)
        // Sizes are design px at 1080 lines, scaled to the real screen like the Flutter side.
        val u = h / 1080f
        timePaint.textSize = 120 * u
        linePaint.textSize = 40 * u
        if (overSky) {
            for (paint in listOf(timePaint, linePaint, iconPaint)) paint.setShadowLayer(10 * u, 0f, 2 * u, SHADOW)
        }
        position = null
        moveBlock()
    }

    /** Runs again just after the next minute boundary. */
    private fun scheduleTick(runnable: Runnable) {
        val now = System.currentTimeMillis()
        val delay = MINUTE - now % MINUTE + 20
        postDelayed(runnable, delay)
    }

    private fun moveBlock() {
        if (width == 0 || height == 0) return
        val (blockWidth, blockHeight) = blockSize()
        val next = planner.next(position, blockWidth, blockHeight, width.toFloat(), height.toFloat(), Random.Default)
        val start = position
        if (start == null) {
            position = next
            return
        }
        animator?.cancel()
        animator = ValueAnimator.ofFloat(0f, 1f).apply {
            duration = DRIFT_MS
            interpolator = AccelerateDecelerateInterpolator()
            addUpdateListener {
                progress = it.animatedValue as Float
                position = Spot(start.x + (next.x - start.x) * progress, start.y + (next.y - start.y) * progress)
                invalidate()
            }
            start()
        }
    }

    private fun lines(): List<String> {
        val now = Date()
        return listOfNotNull(timeFormat.format(now), if (data.showDate) dateFormat.format(now) else null)
    }

    private fun blockSize(): Pair<Float, Float> {
        val now = Date()
        var widest = timePaint.measureText(timeFormat.format(now))
        var height = timePaint.textSize * 1.2f
        if (data.showDate) {
            widest = max(widest, linePaint.measureText(dateFormat.format(now)))
            height += linePaint.textSize * 1.4f
        }
        data.weather?.let {
            widest = max(widest, linePaint.textSize * 1.5f + linePaint.measureText(it.text))
            height += linePaint.textSize * 1.6f
        }
        return widest to height
    }

    override fun onDraw(canvas: Canvas) {
        drawBackground(canvas)
        val spot = position ?: return
        val (blockWidth, _) = blockSize()
        // Fade a little while gliding (alpha dips to 60% halfway), so the move is soft.
        val alpha = if (progress < 1f) (255 * (1f - 0.4f * sin(Math.PI * progress).toFloat())).toInt() else 255
        timePaint.alpha = alpha
        linePaint.alpha = alpha
        iconPaint.alpha = alpha
        val right = spot.x + blockWidth
        if (overSky) drawScrim(canvas, spot, alpha)
        val texts = lines()
        var baseline = spot.y + timePaint.textSize
        drawRight(canvas, texts[0], right, baseline, timePaint)
        if (texts.size > 1) {
            baseline += linePaint.textSize * 1.4f
            drawRight(canvas, texts[1], right, baseline, linePaint)
        }
        data.weather?.let {
            baseline += linePaint.textSize * 1.6f
            val textWidth = linePaint.measureText(it.text)
            drawRight(canvas, it.text, right, baseline, linePaint)
            val icon = linePaint.textSize * 1.1f
            WeatherGlyph.draw(canvas, it.kind, it.isDay, right - textWidth - icon * 1.3f, baseline - icon * 0.9f, icon, iconPaint)
        }
    }

    /** A rounded dark panel just behind the block (not the whole screen), fading with it. */
    private fun drawScrim(canvas: Canvas, spot: Spot, alpha: Int) {
        val (blockWidth, blockHeight) = blockSize()
        val pad = linePaint.textSize * 0.8f
        scrimPaint.alpha = SCRIM_ALPHA * alpha / 255
        canvas.drawRoundRect(spot.x - pad, spot.y - pad / 2, spot.x + blockWidth + pad, spot.y + blockHeight + pad / 2, pad, pad, scrimPaint)
    }

    private fun drawBackground(canvas: Canvas) {
        // The weather sky is a separate Flutter view under this one: leave the view transparent.
        if (!overSky) canvas.drawColor(Color.BLACK)
    }

    private fun drawRight(canvas: Canvas, text: String, right: Float, baseline: Float, paint: Paint) {
        canvas.drawText(text, right - paint.measureText(text), baseline, paint)
    }

    private fun textPaint(face: Typeface, colour: Int) = Paint(Paint.ANTI_ALIAS_FLAG).apply {
        typeface = face
        color = colour
    }

    /** Inter ships inside the Flutter assets of the same APK. */
    private fun font(file: String, fallback: Typeface): Typeface = try {
        Typeface.createFromAsset(context.assets, "flutter_assets/assets/fonts/$file")
    } catch (e: RuntimeException) {
        fallback
    }

    private companion object {
        const val MINUTE = 60_000L
        const val DRIFT_MS = 2_000L
        val SECONDARY = Color.rgb(0xB8, 0xBD, 0xC6)
        val SHADOW = Color.argb(0xB3, 0, 0, 0)
        const val SCRIM_ALPHA = 0x8C // 55% black, as Home's clock corner (1.5.3; was 35%)
    }
}
