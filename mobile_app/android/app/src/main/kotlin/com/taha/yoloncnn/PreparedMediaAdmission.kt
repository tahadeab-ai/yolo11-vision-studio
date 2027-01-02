package com.taha.yoloncnn

/**
 * Pure metadata admission for the existing prepared-photo/video bitmap only.
 * It does not inspect native pixels, invoke JNI, validate the exported ABI,
 * or prove the size/content/processing of a native-generated NV21 buffer.
 */
internal object PreparedMediaAdmission {
    const val WIDTH = 480
    const val HEIGHT = 640
    const val ORIENTATION = 0
    private const val MAX_ROW_BYTES = 4096
    private const val MAX_ALLOCATION_BYTES = 4 * 1024 * 1024

    /**
     * Returns the expected packed NV21 byte count for an admitted RGBA bitmap
     * geometry, not an observation of bytes produced by the native bridge.
     * The fixed producer always creates a fresh 480x640 ARGB_8888 Bitmap.
     */
    fun expectedNv21Bytes(
        width: Int,
        height: Int,
        rowBytes: Int,
        byteCount: Int,
        allocationByteCount: Int,
        argb8888: Boolean,
        recycled: Boolean,
        orientation: Int,
    ): Int? {
        if (recycled || !argb8888 || orientation != ORIENTATION) return null
        if (width != WIDTH || height != HEIGHT || width % 2 != 0 || height % 2 != 0) return null

        val minimumStride = width.toLong() * 4L
        val stride = rowBytes.toLong()
        if (stride < minimumStride || stride > MAX_ROW_BYTES || stride % 4L != 0L) return null
        val rgbaBytes = stride * height.toLong()
        if (rgbaBytes <= 0L || rgbaBytes > MAX_ALLOCATION_BYTES ||
            byteCount.toLong() != rgbaBytes ||
            allocationByteCount.toLong() < rgbaBytes ||
            allocationByteCount > MAX_ALLOCATION_BYTES
        ) return null

        val pixels = width.toLong() * height.toLong()
        val nv21Bytes = pixels + pixels / 2L
        if (nv21Bytes <= 0L || nv21Bytes > Int.MAX_VALUE) return null
        return nv21Bytes.toInt()
    }
}
