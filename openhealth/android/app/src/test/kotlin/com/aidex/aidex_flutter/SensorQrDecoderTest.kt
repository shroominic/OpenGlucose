package com.aidex.aidex_flutter

import com.google.zxing.BarcodeFormat
import com.google.zxing.MultiFormatWriter
import java.nio.ByteBuffer
import org.junit.Assert.assertEquals
import org.junit.Assert.assertNull
import org.junit.Test

class SensorQrDecoderTest {
    private fun frame(vararg formats: BarcodeFormat): ByteBuffer {
        val stride = 528
        val bytes = ByteArray(stride * 256 + 1) { 0xff.toByte() }
        formats.forEachIndexed { index, type ->
            val code = MultiFormatWriter().encode("SAMPLE$index", type, 192, 192)
            for (y in 0 until code.height) for (x in 0 until code.width) {
                if (code[x, y]) bytes[1 + (y + 32) * stride + x + 32 + index * 256] = 0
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

    @Test fun rejectsMultipleCodesAndBlankOrTruncatedFrames() {
        val pair = frame(BarcodeFormat.QR_CODE, BarcodeFormat.QR_CODE)
        assertNull(SensorQrDecoder.decode(pair, 512, 256, 528))
        assertNull(SensorQrDecoder.decode(frame(), 512, 256, 528))
        assertNull(SensorQrDecoder.decode(frame(BarcodeFormat.QR_CODE), 512, 257, 528))
        assertNull(SensorQrDecoder.decode(frame(), 512, 256, 511))
    }
}
