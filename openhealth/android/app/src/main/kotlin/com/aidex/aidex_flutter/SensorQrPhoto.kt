package com.aidex.aidex_flutter

import android.content.ContentResolver
import android.content.Context
import android.graphics.BitmapFactory
import android.net.Uri
import android.os.CancellationSignal
import java.io.InputStream

/** Read the one temporary picker grant into memory. Never reopen a mutable source between passes. */
internal object SensorQrPhoto {
    private const val MAX_BYTES = 16 * 1024 * 1024

    fun read(context: Context, uri: Uri, signal: CancellationSignal): String? {
        if (uri.scheme != ContentResolver.SCHEME_CONTENT) return null
        val authority = uri.authority ?: return null
        val provider = context.packageManager.resolveContentProvider(authority, 0)
        if (provider?.applicationInfo?.uid == context.applicationInfo.uid) return null
        val descriptor = context.contentResolver.openAssetFileDescriptor(uri, "r", signal) ?: return null
        val bytes: ByteArray
        val count: Int
        descriptor.use {
            val length = it.length
            if (length == 0L || length > MAX_BYTES) return null
            bytes = ByteArray(if (length < 0) MAX_BYTES else length.toInt())
            count = it.createInputStream().use { input ->
                readBounded(input, bytes, signal::throwIfCanceled) ?: return null
            }
            if (length >= 0 && count.toLong() != length) return null
        }
        signal.throwIfCanceled()
        val options = BitmapFactory.Options().apply { inJustDecodeBounds = true }
        BitmapFactory.decodeByteArray(bytes, 0, count, options)
        options.inSampleSize = sampleSize(options.outWidth, options.outHeight) ?: return null
        options.inJustDecodeBounds = false
        signal.throwIfCanceled()
        val bitmap = BitmapFactory.decodeByteArray(bytes, 0, count, options) ?: return null
        try {
            return SensorQrDecoder.decodePhoto(bitmap.width, bitmap.height) { y, row ->
                signal.throwIfCanceled()
                bitmap.getPixels(row, 0, row.size, 0, y, row.size, 1)
            }
        } finally {
            bitmap.recycle()
        }
    }

    internal fun readBounded(input: InputStream, bytes: ByteArray, checkActive: () -> Unit): Int? {
        var count = 0
        while (count < bytes.size) {
            checkActive()
            val read = input.read(bytes, count, bytes.size - count)
            if (read < 0) return count.takeIf { it > 0 }
            if (read == 0) return null
            count += read
        }
        checkActive()
        return count.takeIf { input.read() == -1 }
    }

    internal fun sampleSize(width: Int, height: Int): Int? {
        if (width !in 1..16384 || height !in 1..16384 || width.toLong() * height > 100_000_000) {
            return null
        }
        var sample = 1
        while (true) {
            val w = (width + sample - 1) / sample
            val h = (height + sample - 1) / sample
            if (w <= 4096 && h <= 4096 && w * h <= SensorQrDecoder.MAX_PIXELS) return sample
            sample *= 2
        }
    }
}
