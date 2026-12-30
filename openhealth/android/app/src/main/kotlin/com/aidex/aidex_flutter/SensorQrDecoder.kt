package com.aidex.aidex_flutter

import com.google.zxing.BinaryBitmap
import com.google.zxing.NotFoundException
import com.google.zxing.PlanarYUVLuminanceSource
import com.google.zxing.ReaderException
import com.google.zxing.common.BitArray
import com.google.zxing.common.BitMatrix
import com.google.zxing.common.HybridBinarizer
import com.google.zxing.datamatrix.DataMatrixReader
import com.google.zxing.multi.GenericMultipleBarcodeReader
import com.google.zxing.multi.MultipleBarcodeReader
import com.google.zxing.multi.qrcode.QRCodeMultiReader
import java.nio.ByteBuffer

/** The reader consumes only luminance. No image or payload is retained between frames. */
internal object SensorQrDecoder {
    const val MAX_PIXELS = 4_194_304

    fun decode(y: ByteBuffer, width: Int, height: Int, stride: Int): String? {
        if (width <= 0 || height <= 0 || stride < width ||
            width.toLong() * height > MAX_PIXELS ||
            (height - 1L) * stride + width > y.remaining()
        ) return null
        // Android can omit trailing padding in the final row.
        val bytes = ByteArray(width * height)
        val copy = y.duplicate()
        for (row in 0 until height) {
            copy.position(y.position() + row * stride)
            copy.get(bytes, row * width, width)
        }
        return decodeLuminance(bytes, width, height)
    }

    fun decodePhoto(width: Int, height: Int, readRow: (Int, IntArray) -> Unit): String? {
        if (width !in 1..4096 || height !in 1..4096 || width * height > MAX_PIXELS) return null
        // Convert one ARGB row at a time. Composite transparent pixels onto white.
        val row = IntArray(width)
        val bytes = ByteArray(width * height)
        for (y in 0 until height) {
            readRow(y, row)
            for (x in row.indices) {
                val pixel = row[x]
                val alpha = pixel ushr 24
                val gray = ((pixel shr 16 and 255) + 2 * (pixel shr 8 and 255) + (pixel and 255)) / 4
                bytes[y * width + x] = (255 - (255 - gray) * alpha / 255).toByte()
            }
        }
        return decodeLuminance(bytes, width, height)
    }

    private fun decodeLuminance(bytes: ByteArray, width: Int, height: Int): String? {
        val source = PlanarYUVLuminanceSource(bytes, width, height, 0, 0, width, height, false)
        val bitmap = BinaryBitmap(HybridBinarizer(source))
        val codes = mutableSetOf<String>()
        fun collect(reader: MultipleBarcodeReader, region: BinaryBitmap) {
            try {
                for (code in reader.decodeMultiple(region)) codes.add(code.text)
            } catch (_: NotFoundException) {
                // Another region or format may still contain a label.
            }
        }
        val qr = QRCodeMultiReader()
        collect(qr, bitmap)
        if (codes.size > 1) return null
        val reader = DataMatrixReader()
        // ZXing searches Data Matrix from the center of its input. Center
        // a crop on isolated labels regardless of their location or scale,
        // including when the full-frame QR reader already returned a code.
        val bits = try {
            bitmap.blackMatrix
        } catch (_: NotFoundException) {
            return null
        }
        // A cluttered frame must not cause unbounded work or allow a
        // partially checked result. Try again with the label closer.
        var probes = 0
        var remainingPixels = width * height * 2
        for (box in labelRegions(bits)) {
            probes++
            remainingPixels -= box.width * box.height
            if (codes.size > 1 || probes > 32 || remainingPixels < 0) return null
            val crop = bitmap.crop(box.x, box.y, box.width, box.height)
            collect(qr, crop)
            try {
                codes.add(reader.decode(crop).text)
            } catch (_: ReaderException) {
                // A region may contain text, a QR code, or only part of a label.
            }
        }
        // A textured background can hide the border of a label. Keep the
        // center and edge searches as a fallback for those frames.
        val matrix = GenericMultipleBarcodeReader(reader)
        fun windows(size: Int): List<Pair<Int, Int>> {
            val span = size * 3 / 5
            return if (span < 24) listOf(0 to size)
                else listOf(0 to size, 0 to span, size - span to span)
        }
        val columns = windows(width)
        for ((y, h) in windows(height)) {
            for ((x, w) in columns) {
                if (codes.size > 1) return null
                collect(matrix, if (w == width && h == height) bitmap else bitmap.crop(x, y, w, h))
            }
        }
        // The same code printed twice is not ambiguous. Different codes are.
        return codes.singleOrNull()?.takeIf { it.isNotBlank() && it.length <= 4096 }
    }

    private data class Box(val x: Int, val y: Int, val width: Int, val height: Int)

    // A Data Matrix has two connected dark sides. Their component spans
    // the label even if individual modules in the interior are separate.
    private fun labelRegions(bits: BitMatrix): Sequence<Box> = sequence {
        val tile = 8
        val columns = (bits.width + tile - 1) / tile
        val rows = (bits.height + tile - 1) / tile
        val dark = BooleanArray(columns * rows)
        val row = BitArray(bits.width)
        // Reduce the existing binary frame to tiles, skipping blank runs.
        for (y in 0 until bits.height) {
            bits.getRow(y, row)
            var x = row.getNextSet(0)
            while (x < bits.width) {
                dark[y / tile * columns + x / tile] = true
                x = row.getNextSet((x / tile + 1) * tile)
            }
        }
        val pending = IntArray(dark.size)
        for (start in dark.indices) {
            if (!dark[start]) continue
            var left = start % columns
            var right = left
            var top = start / columns
            var bottom = top
            var count = 1
            dark[start] = false
            pending[0] = start
            while (count > 0) {
                val index = pending[--count]
                val x = index % columns
                val y = index / columns
                left = minOf(left, x)
                right = maxOf(right, x)
                top = minOf(top, y)
                bottom = maxOf(bottom, y)
                for (r in maxOf(0, y - 1)..minOf(rows - 1, y + 1)) {
                    for (c in maxOf(0, x - 1)..minOf(columns - 1, x + 1)) {
                        val next = r * columns + c
                        if (!dark[next]) continue
                        dark[next] = false
                        pending[count++] = next
                    }
                }
            }
            // Ignore tiny specks and leave a one-tile white margin for ZXing.
            if (right - left < 2 || bottom - top < 2) continue
            val x = maxOf(0, (left - 1) * tile)
            val y = maxOf(0, (top - 1) * tile)
            val w = minOf(bits.width, (right + 2) * tile) - x
            val h = minOf(bits.height, (bottom + 2) * tile) - y
            if (w != bits.width || h != bits.height) yield(Box(x, y, w, h))
        }
    }
}
