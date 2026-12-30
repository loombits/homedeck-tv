package com.loombits.homedeck

import android.content.ContentUris
import android.content.Context
import android.graphics.Bitmap
import android.graphics.BitmapFactory
import android.graphics.Matrix
import android.media.ExifInterface
import android.net.Uri
import android.os.Build
import android.provider.MediaStore
import java.io.ByteArrayOutputStream
import kotlin.math.min

/**
 * The storage picker's pictures: lists JPEG / PNG / WebP files in the TV's Pictures and Download
 * folders through MediaStore, and decodes one shrunk to a maximum size as JPEG bytes.
 * Only MediaStore image URIs are accepted, so Dart cannot make it read anything else.
 */
class ImageLibrary(private val context: Context) {
    fun list(): List<Map<String, Any>> {
        val collection = MediaStore.Images.Media.EXTERNAL_CONTENT_URI
        val modern = Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q
        val pathColumn = if (modern) MediaStore.Images.Media.RELATIVE_PATH else @Suppress("DEPRECATION") MediaStore.Images.Media.DATA
        val projection = arrayOf(
            MediaStore.Images.Media._ID,
            MediaStore.Images.Media.DISPLAY_NAME,
            MediaStore.Images.Media.DATE_TAKEN,
            MediaStore.Images.Media.DATE_ADDED,
        )
        val folders = if (modern) arrayOf("Pictures/%", "Download/%") else arrayOf("%/Pictures/%", "%/Download/%")
        val selection = "($pathColumn LIKE ? OR $pathColumn LIKE ?) AND ${MediaStore.Images.Media.MIME_TYPE} IN (?, ?, ?)"
        val args = folders + arrayOf("image/jpeg", "image/png", "image/webp")
        val images = ArrayList<Map<String, Any>>()
        context.contentResolver.query(collection, projection, selection, args, "${MediaStore.Images.Media.DATE_ADDED} DESC")?.use { cursor ->
            val id = cursor.getColumnIndexOrThrow(MediaStore.Images.Media._ID)
            val name = cursor.getColumnIndexOrThrow(MediaStore.Images.Media.DISPLAY_NAME)
            val taken = cursor.getColumnIndexOrThrow(MediaStore.Images.Media.DATE_TAKEN)
            val added = cursor.getColumnIndexOrThrow(MediaStore.Images.Media.DATE_ADDED)
            while (cursor.moveToNext() && images.size < MAX_IMAGES) {
                val takenMs = cursor.getLong(taken)
                images.add(
                    mapOf(
                        "uri" to ContentUris.withAppendedId(collection, cursor.getLong(id)).toString(),
                        "name" to (cursor.getString(name) ?: ""),
                        "dateTaken" to if (takenMs > 0) takenMs else cursor.getLong(added) * 1000,
                    ),
                )
            }
        }
        return images
    }

    /** Decodes [uriText] to fit inside [maxWidth] x [maxHeight] (turned upright), as JPEG quality 90. */
    fun read(uriText: String, maxWidth: Int, maxHeight: Int): ByteArray? {
        val uri = Uri.parse(uriText)
        if (uri.scheme != "content" || uri.authority != MediaStore.AUTHORITY) return null
        if (maxWidth !in 1..MAX_SIDE || maxHeight !in 1..MAX_SIDE) return null
        val resolver = context.contentResolver
        val bounds = BitmapFactory.Options().apply { inJustDecodeBounds = true }
        resolver.openInputStream(uri)?.use { BitmapFactory.decodeStream(it, null, bounds) } ?: return null
        if (bounds.outWidth <= 0 || bounds.outHeight <= 0) return null
        val rotation = resolver.openInputStream(uri)?.use { rotationOf(ExifInterface(it)) } ?: 0
        val (fitWidth, fitHeight) = if (rotation % 180 == 0) maxWidth to maxHeight else maxHeight to maxWidth
        val options = BitmapFactory.Options().apply { inSampleSize = ImageSampling.sampleSize(bounds.outWidth, bounds.outHeight, fitWidth, fitHeight) }
        val decoded = resolver.openInputStream(uri)?.use { BitmapFactory.decodeStream(it, null, options) } ?: return null
        val scale = min(1f, min(fitWidth.toFloat() / decoded.width, fitHeight.toFloat() / decoded.height))
        val matrix = Matrix().apply {
            postScale(scale, scale)
            postRotate(rotation.toFloat())
        }
        val upright = Bitmap.createBitmap(decoded, 0, 0, decoded.width, decoded.height, matrix, true)
        if (upright !== decoded) decoded.recycle()
        val out = ByteArrayOutputStream()
        upright.compress(Bitmap.CompressFormat.JPEG, 90, out)
        upright.recycle()
        return out.toByteArray()
    }

    private fun rotationOf(exif: ExifInterface): Int = when (exif.getAttributeInt(ExifInterface.TAG_ORIENTATION, ExifInterface.ORIENTATION_NORMAL)) {
        ExifInterface.ORIENTATION_ROTATE_90 -> 90
        ExifInterface.ORIENTATION_ROTATE_180 -> 180
        ExifInterface.ORIENTATION_ROTATE_270 -> 270
        else -> 0
    }

    private companion object {
        const val MAX_IMAGES = 500
        const val MAX_SIDE = 3840
    }
}

/** Pure decode-size maths for [ImageLibrary], free of Android types so it runs as a JVM unit test. */
object ImageSampling {
    /**
     * The power-of-two `inSampleSize` for a [width] x [height] picture shown inside [fitWidth] x
     * [fitHeight]: the largest one that still leaves the picture at least as big as the box on one side.
     * Both decoded sides are then under twice the box, whatever the shape, so a 40000 x 1080 panorama
     * cannot be decoded at full size. The exact fit is done afterwards by scaling.
     */
    fun sampleSize(width: Int, height: Int, fitWidth: Int, fitHeight: Int): Int {
        if (width <= 0 || height <= 0 || fitWidth <= 0 || fitHeight <= 0) return 1
        var sample = 1
        while (sample < MAX_SAMPLE && (width / (sample * 2) >= fitWidth || height / (sample * 2) >= fitHeight)) sample *= 2
        return sample
    }

    /**
     * The power-of-two `inSampleSize` for a picture that is centre-cropped to fill [fitWidth] x
     * [fitHeight]: the largest one that keeps both sides at least as big as the box.
     */
    fun coverSampleSize(width: Int, height: Int, fitWidth: Int, fitHeight: Int): Int {
        if (width <= 0 || height <= 0 || fitWidth <= 0 || fitHeight <= 0) return 1
        var sample = 1
        while (sample < MAX_SAMPLE && width / (sample * 2) >= fitWidth && height / (sample * 2) >= fitHeight) sample *= 2
        return sample
    }

    private const val MAX_SAMPLE = 1 shl 20
}
