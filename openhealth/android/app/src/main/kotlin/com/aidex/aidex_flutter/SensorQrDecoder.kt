package com.aidex.aidex_flutter

import com.google.zxing.BinaryBitmap
import com.google.zxing.NotFoundException
import com.google.zxing.PlanarYUVLuminanceSource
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
        collect(QRCodeMultiReader(), bitmap)
        val matrix = GenericMultipleBarcodeReader(DataMatrixReader())
        // ZXing starts a Data Matrix search at the center. Shift that point
        // toward each edge and corner. Always check for a second, conflicting
        // code, even when the full frame already yielded a QR or Data Matrix.
        // A small corner label can end before the 30% search point.
        // Probe the outer thirds too, including along just one axis.
        // At most 25 top-level crops, with a combined area below 8.3 frames.
        fun windows(size: Int) = buildList {
            add(0 to size)
            for (span in intArrayOf(size * 3 / 5, size / 3)) {
                if (span < 24) break
                add(0 to span)
                add(size - span to span)
            }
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
}
