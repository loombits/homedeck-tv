package com.loombits.homedeck

import android.graphics.Canvas
import android.graphics.Paint
import android.graphics.Path
import android.graphics.RectF
import kotlin.math.cos
import kotlin.math.sin

/**
 * Draws a simple line weather icon (sun, moon, cloud, rain, snow, storm, fog) in a [size] square,
 * close to the outlined icons on the home screen. Canvas shapes only, so no icon files are needed.
 */
object WeatherGlyph {
    // Reused on every frame instead of allocated in draw (the screensaver redraws often). Only ever
    // used from the main thread.
    private val stroke = Paint()
    private val dot = Paint()

    fun draw(canvas: Canvas, kind: WeatherKind, isDay: Boolean, left: Float, top: Float, size: Float, paint: Paint) {
        stroke.set(paint)
        stroke.style = Paint.Style.STROKE
        stroke.strokeWidth = size * 0.07f
        stroke.strokeCap = Paint.Cap.ROUND
        stroke.strokeJoin = Paint.Join.ROUND
        canvas.save()
        canvas.translate(left, top)
        when (kind) {
            WeatherKind.CLEAR -> if (isDay) sun(canvas, size, stroke) else moon(canvas, size, stroke)
            WeatherKind.CLOUDY -> cloud(canvas, size, stroke, 0f)
            WeatherKind.FOG -> for (i in 0..2) {
                val y = size * (0.35f + i * 0.18f)
                canvas.drawLine(size * 0.15f, y, size * 0.85f, y, stroke)
            }
            WeatherKind.RAIN -> {
                cloud(canvas, size, stroke, -size * 0.12f)
                for (i in 0..2) {
                    val x = size * (0.32f + i * 0.18f)
                    canvas.drawLine(x, size * 0.72f, x - size * 0.06f, size * 0.9f, stroke)
                }
            }
            WeatherKind.SNOW -> {
                cloud(canvas, size, stroke, -size * 0.12f)
                dot.set(stroke)
                dot.style = Paint.Style.FILL
                for (i in 0..2) canvas.drawCircle(size * (0.32f + i * 0.18f), size * 0.82f, size * 0.045f, dot)
            }
            WeatherKind.STORM -> {
                cloud(canvas, size, stroke, -size * 0.12f)
                val bolt = Path().apply {
                    moveTo(size * 0.55f, size * 0.62f)
                    lineTo(size * 0.42f, size * 0.8f)
                    lineTo(size * 0.56f, size * 0.8f)
                    lineTo(size * 0.45f, size * 0.97f)
                }
                canvas.drawPath(bolt, stroke)
            }
        }
        canvas.restore()
    }

    private fun sun(canvas: Canvas, size: Float, paint: Paint) {
        val c = size / 2
        canvas.drawCircle(c, c, size * 0.2f, paint)
        for (i in 0 until 8) {
            val a = Math.PI * i / 4
            val inner = size * 0.32f
            val outer = size * 0.45f
            canvas.drawLine(c + inner * cos(a).toFloat(), c + inner * sin(a).toFloat(), c + outer * cos(a).toFloat(), c + outer * sin(a).toFloat(), paint)
        }
    }

    private fun moon(canvas: Canvas, size: Float, paint: Paint) {
        val path = Path().apply {
            addArc(RectF(size * 0.15f, size * 0.15f, size * 0.85f, size * 0.85f), 60f, 250f)
            arcTo(RectF(size * 0.35f, size * 0.12f, size * 0.95f, size * 0.72f), 200f, -150f)
        }
        canvas.drawPath(path, paint)
    }

    private fun cloud(canvas: Canvas, size: Float, paint: Paint, shift: Float) {
        val path = Path().apply {
            moveTo(size * 0.25f, size * 0.75f + shift)
            arcTo(RectF(size * 0.08f, size * 0.47f + shift, size * 0.4f, size * 0.79f + shift), 90f, 180f)
            arcTo(RectF(size * 0.25f, size * 0.25f + shift, size * 0.7f, size * 0.7f + shift), 200f, 150f)
            arcTo(RectF(size * 0.58f, size * 0.45f + shift, size * 0.92f, size * 0.79f + shift), 270f, 180f)
            close()
        }
        canvas.drawPath(path, paint)
    }
}
