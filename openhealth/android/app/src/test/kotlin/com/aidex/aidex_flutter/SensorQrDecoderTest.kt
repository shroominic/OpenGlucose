package com.aidex.aidex_flutter

import com.google.zxing.BarcodeFormat
import com.google.zxing.MultiFormatWriter
import java.nio.ByteBuffer
import org.junit.Assert.assertEquals
import org.junit.Assert.assertNull
import org.junit.Test

class SensorQrDecoderTest {
    private fun frame(vararg formats: BarcodeFormat, same: Boolean = false): ByteBuffer {
        val stride = 528
        val bytes = ByteArray(stride * 256 + 1) { 0xff.toByte() }
        // A Data Matrix is found only from the image center, so center one code.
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
        val pair = frame(BarcodeFormat.QR_CODE, BarcodeFormat.QR_CODE, same = true)
        assertEquals("SAMPLE0", SensorQrDecoder.decode(pair, 512, 256, 528))
    }

    @Test fun rejectsMultipleCodesAndBlankOrTruncatedFrames() {
        val pair = frame(BarcodeFormat.QR_CODE, BarcodeFormat.QR_CODE)
        assertNull(SensorQrDecoder.decode(pair, 512, 256, 528))
        assertNull(SensorQrDecoder.decode(frame(), 512, 256, 528))
        assertNull(SensorQrDecoder.decode(frame(BarcodeFormat.QR_CODE), 512, 257, 528))
        assertNull(SensorQrDecoder.decode(frame(), 512, 256, 511))
    }
}
