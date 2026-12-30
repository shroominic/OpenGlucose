package com.aidex.aidex_flutter

import com.google.zxing.BarcodeFormat
import com.google.zxing.MultiFormatWriter
import java.nio.ByteBuffer
import java.util.concurrent.CancellationException
import org.junit.Assert.assertEquals
import org.junit.Assert.assertNull
import org.junit.Assert.assertThrows
import org.junit.Test

class SensorQrDecoderTest {
    private fun frame(vararg formats: BarcodeFormat, same: Boolean = false): ByteBuffer {
        val stride = 528
        val bytes = ByteArray(stride * 256 + 1) { 0xff.toByte() }
        val left = if (formats.size == 1) 160 else 32
        formats.forEachIndexed { index, type ->
            val code = MultiFormatWriter().encode("SAMPLE${if (same) 0 else index}", type, 192, 192)
            for (y in 0 until code.height) for (x in 0 until code.width) {
                if (code[x, y]) bytes[1 + (y + 32) * stride + x + left + index * 256] = 0
            }
        }
        return ByteBuffer.wrap(bytes).apply {
            position(1)
            limit(bytes.size - 16)
        }
    }

    @Test fun readsQrAndDataMatrixWithPaddedRowsAndUnpaddedLastRow() {
        for (type in listOf(BarcodeFormat.QR_CODE, BarcodeFormat.DATA_MATRIX)) {
            val image = frame(type)
            assertEquals("SAMPLE0", SensorQrDecoder.decode(image, 512, 256, 528))
            assertEquals(1, image.position())
        }
    }

    @Test fun acceptsOneCodePrintedTwice() {
        for (type in listOf(BarcodeFormat.QR_CODE, BarcodeFormat.DATA_MATRIX)) {
            val pair = frame(type, type, same = true)
            assertEquals("SAMPLE0", SensorQrDecoder.decode(pair, 512, 256, 528))
        }
    }

    @Test fun findsDataMatrixAwayFromCenterInCameraAndPhoto() {
        val code = MultiFormatWriter().encode("SAMPLE", BarcodeFormat.DATA_MATRIX, 128, 128)
        val offsets = listOf(24, 48, 192, 336, 360)
        for (top in offsets) for (left in offsets) {
            val image = ByteArray(512 * 512) { 0xff.toByte() }
            for (y in 0 until code.height) for (x in 0 until code.width) {
                if (code[x, y]) image[(top + y) * 512 + left + x] = 0
            }
            assertEquals("SAMPLE", SensorQrDecoder.decode(ByteBuffer.wrap(image), 512, 512, 512))
            assertEquals("SAMPLE", SensorQrDecoder.decodePhoto(512, 512) { y, row ->
                for (x in row.indices) row[x] = if (image[y * 512 + x].toInt() == 0) 0xff000000.toInt() else -1
            })
        }
    }

    @Test fun checksConflictingLabelsAcrossFrameSizesAndPositions() {
        val writer = MultiFormatWriter()
        data class Scene(val width: Int, val height: Int, val left: Int, val top: Int, val size: Int)
        val scenes = listOf(
            Scene(1024, 1024, 24, 24, 128),
            Scene(1920, 1080, 1617, 715, 96),
            Scene(768, 1536, 251, 103, 160),
            Scene(2048, 2048, 1301, 881, 80),
        ) + listOf(24, 360).flatMap { top ->
            listOf(24, 360).map { left -> Scene(512, 512, left, top, 128) }
        }
        for ((width, height, left, top, size) in scenes) {
            val image = ByteArray(width * height) { 0xff.toByte() }
            fun draw(format: BarcodeFormat, text: String, x: Int, y: Int, side: Int) {
                val code = writer.encode(text, format, side, side)
                for (row in 0 until code.height) for (column in 0 until code.width) {
                    if (code[column, row]) image[(y + row) * width + x + column] = 0
                }
            }
            fun camera() = SensorQrDecoder.decode(ByteBuffer.wrap(image), width, height, width)
            fun photo() = SensorQrDecoder.decodePhoto(width, height) { y, row ->
                for (x in row.indices) row[x] = if (image[y * width + x].toInt() == 0) 0xff000000.toInt() else -1
            }
            val scene = "${width}x$height at ($left,$top)"
            draw(BarcodeFormat.QR_CODE, "OTHER", width / 2 - 64, height / 2 - 64, 128)
            assertEquals(scene, "OTHER", camera())
            assertEquals(scene, "OTHER", photo())
            draw(BarcodeFormat.DATA_MATRIX, "SAMPLE", left, top, size)
            assertNull(scene, camera())
            assertNull(scene, photo())
            image.fill(0xff.toByte())
            draw(BarcodeFormat.DATA_MATRIX, "SAMPLE", left, top, size)
            assertEquals(scene, "SAMPLE", camera())
            assertEquals(scene, "SAMPLE", photo())
        }
    }

    @Test fun rejectsPartialResultWhenRegionBudgetRunsOut() {
        val image = ByteArray(512 * 512) { 0xff.toByte() }
        val code = MultiFormatWriter().encode("SAMPLE", BarcodeFormat.QR_CODE, 128, 128)
        for (y in 0 until code.height) for (x in 0 until code.width) {
            if (code[x, y]) image[(y + 192) * 512 + x + 192] = 0
        }
        fun decode() = SensorQrDecoder.decode(ByteBuffer.wrap(image), 512, 512, 512)
        assertEquals("SAMPLE", decode())
        for (top in listOf(8, 64, 400, 456)) for (left in 8..456 step 56) {
            for (row in top until top + 24) {
                image.fill(0, row * 512 + left, row * 512 + left + 24)
            }
        }
        assertNull(decode())
    }

    @Test fun offCenterMatrixCannotBeSilentlyIgnoredNextToAnotherCode() {
        for (type in listOf(BarcodeFormat.QR_CODE, BarcodeFormat.DATA_MATRIX)) {
            val pair = frame(type, BarcodeFormat.DATA_MATRIX)
            assertNull(SensorQrDecoder.decode(pair, 512, 256, 528))
        }
    }

    @Test fun rejectsMultipleCodesAndBlankOrTruncatedFrames() {
        val pair = frame(BarcodeFormat.QR_CODE, BarcodeFormat.QR_CODE)
        assertNull(SensorQrDecoder.decode(pair, 512, 256, 528))
        assertNull(SensorQrDecoder.decode(frame(), 512, 256, 528))
        assertNull(SensorQrDecoder.decode(frame(BarcodeFormat.QR_CODE), 512, 257, 528))
        assertNull(SensorQrDecoder.decode(frame(), 512, 256, 511))
    }

    @Test fun photoPreservesExactTextAndRejectsAmbiguousOrEmptySelections() {
        val payload = "AiDeX-SaMpLe0123X"
        for (format in listOf(BarcodeFormat.QR_CODE, BarcodeFormat.DATA_MATRIX)) {
            val code = MultiFormatWriter().encode(payload, format, 224, 224)
            val value = SensorQrDecoder.decodePhoto(256, 256) { y, row ->
                row.fill(0) // Transparent background.
                if (y in 16..239) {
                    for (x in 16..239) if (code[x - 16, y - 16]) row[x] = 0xff000000.toInt()
                }
            }
            assertEquals(payload, value)
        }
        val pair = frame(BarcodeFormat.QR_CODE, BarcodeFormat.QR_CODE)
        assertNull(SensorQrDecoder.decodePhoto(512, 256) { y, row ->
            for (x in row.indices) row[x] = if (pair[1 + y * 528 + x].toInt() == 0) 0xff000000.toInt() else -1
        })
        assertNull(SensorQrDecoder.decodePhoto(256, 256) { _, row -> row.fill(-1) })
    }

    @Test fun boundsEncodedInputEvenWhenTheProviderDoesNotSupplyASize() {
        val bytes = ByteArray(3)
        assertEquals(3, SensorQrPhoto.readBounded("abc".byteInputStream(), bytes) {})
        assertEquals(2, SensorQrPhoto.readBounded("ab".byteInputStream(), bytes) {})
        assertNull(SensorQrPhoto.readBounded("".byteInputStream(), bytes) {})
        assertNull(SensorQrPhoto.readBounded("abcd".byteInputStream(), bytes) {})
        assertThrows(CancellationException::class.java) {
            SensorQrPhoto.readBounded("abc".byteInputStream(), bytes) { throw CancellationException() }
        }
    }

    @Test fun downsamplesBeforeBitmapAllocationAndChecksTheActualDecodedDimensions() {
        assertEquals(1, SensorQrPhoto.sampleSize(2048, 2048))
        assertEquals(2, SensorQrPhoto.sampleSize(2049, 2048))
        assertEquals(2, SensorQrPhoto.sampleSize(4032, 3024))
        assertEquals(4, SensorQrPhoto.sampleSize(6048, 8064))
        assertNull(SensorQrPhoto.sampleSize(12000, 12000))
        assertNull(SensorQrPhoto.sampleSize(1, Int.MAX_VALUE))
        assertNull(SensorQrPhoto.sampleSize(0, 100))
        assertNull(SensorQrDecoder.decodePhoto(3000, 3000) { _, _ -> error("oversize") })
        assertNull(SensorQrDecoder.decodePhoto(Int.MAX_VALUE, 100) { _, _ -> error("overflow") })
    }
}
