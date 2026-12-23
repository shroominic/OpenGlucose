package com.aidex.aidex_flutter

import com.google.zxing.BinaryBitmap
import com.google.zxing.NotFoundException
import com.google.zxing.PlanarYUVLuminanceSource
import com.google.zxing.common.HybridBinarizer
import com.google.zxing.datamatrix.DataMatrixReader
import com.google.zxing.multi.GenericMultipleBarcodeReader
import com.google.zxing.multi.qrcode.QRCodeMultiReader
import java.nio.ByteBuffer

/** The reader consumes only luminance. No image or payload is retained between frames. */
internal object SensorQrDecoder {
    private val readers = listOf(QRCodeMultiReader(), GenericMultipleBarcodeReader(DataMatrixReader()))

    fun decode(y: ByteBuffer, width: Int, height: Int, stride: Int): String? {
        if (width <= 0 || height <= 0 || stride < width ||
            width.toLong() * height > 4_194_304 ||
            (height - 1L) * stride + width > y.remaining()
        ) return null
        // Android can omit trailing padding in the final row.
        val bytes = ByteArray(width * height)
        val copy = y.duplicate()
        for (row in 0 until height) {
            copy.position(y.position() + row * stride)
            copy.get(bytes, row * width, width)
        }
        val source = PlanarYUVLuminanceSource(bytes, width, height, 0, 0, width, height, false)
        val bitmap = BinaryBitmap(HybridBinarizer(source))
        val codes = readers.flatMap { reader ->
            try {
                reader.decodeMultiple(bitmap).asList()
            } catch (_: NotFoundException) {
                emptyList()
            }
        }
        // The same code printed twice is not ambiguous. Different codes are.
        return codes.map { it.text }.distinct().singleOrNull()?.takeIf { it.isNotBlank() && it.length <= 4096 }
    }
}
