package com.taha.yoloncnn

/**
 * Standalone pure Kotlin/JVM receipt. Compile only this file and
 * PreparedMediaAdmission.kt in the isolated qualification, never load Android
 * classes or either native library. No Android instrumentation claim.
 */
internal object PreparedMediaAdmissionContractTest {
    private data class Metadata(
        val width: Int = 480,
        val height: Int = 640,
        val rowBytes: Int = 1920,
        val byteCount: Int = 1228800,
        val allocationByteCount: Int = 1228800,
        val argb8888: Boolean = true,
        val recycled: Boolean = false,
        val orientation: Int = 0,
    ) {
        fun admit(): Int? = PreparedMediaAdmission.expectedNv21Bytes(
            width, height, rowBytes, byteCount, allocationByteCount,
            argb8888, recycled, orientation,
        )
    }

    @JvmStatic
    fun main(args: Array<String>) {
        check(args.isEmpty())
        val valid = Metadata()
        val cases = listOf(
            Triple("packed_current_producer", valid, 460800),
            Triple("aligned_row_padding", valid.copy(rowBytes = 2048, byteCount = 1310720, allocationByteCount = 1310720), 460800),
            Triple("bounded_max_stride", valid.copy(rowBytes = 4096, byteCount = 2621440, allocationByteCount = 4194304), 460800),
            Triple("zero_width", valid.copy(width = 0), null),
            Triple("negative_width", valid.copy(width = -480), null),
            Triple("zero_height", valid.copy(height = 0), null),
            Triple("negative_height", valid.copy(height = -640), null),
            Triple("odd_width", valid.copy(width = 479), null),
            Triple("odd_height", valid.copy(height = 641), null),
            Triple("swapped_dimensions", valid.copy(width = 640, height = 480), null),
            Triple("unnegotiated_even_dimensions", valid.copy(width = 2, height = 2), null),
            Triple("overflow_dimensions", valid.copy(width = Int.MAX_VALUE, height = Int.MAX_VALUE), null),
            Triple("negative_stride", valid.copy(rowBytes = -1920), null),
            Triple("short_stride", valid.copy(rowBytes = 1916, byteCount = 1226240, allocationByteCount = 1226240), null),
            Triple("unaligned_stride", valid.copy(rowBytes = 1921, byteCount = 1229440, allocationByteCount = 1229440), null),
            Triple("oversize_stride", valid.copy(rowBytes = 4100, byteCount = 2624000, allocationByteCount = 2624000), null),
            Triple("overflow_stride", valid.copy(rowBytes = Int.MAX_VALUE), null),
            Triple("short_pixel_storage", valid.copy(byteCount = 1228799), null),
            Triple("extra_pixel_storage", valid.copy(byteCount = 1228801), null),
            Triple("zero_pixel_storage", valid.copy(byteCount = 0), null),
            Triple("negative_pixel_storage", valid.copy(byteCount = -1), null),
            Triple("short_allocation", valid.copy(allocationByteCount = 1228799), null),
            Triple("oversize_allocation", valid.copy(allocationByteCount = 4194305), null),
            Triple("negative_allocation", valid.copy(allocationByteCount = -1), null),
            Triple("unsupported_format", valid.copy(argb8888 = false), null),
            Triple("recycled", valid.copy(recycled = true), null),
            Triple("unnegotiated_90", valid.copy(orientation = 90), null),
            Triple("unnegotiated_180", valid.copy(orientation = 180), null),
            Triple("unnegotiated_270", valid.copy(orientation = 270), null),
            Triple("invalid_orientation", valid.copy(orientation = -1), null),
            Triple("unnegotiated_360", valid.copy(orientation = 360), null),
        )
        check(cases.size == 31 && cases.map { it.first }.toSet().size == 31)
        for ((name, metadata, expected) in cases) {
            check(metadata.admit() == expected) { "Prepared media admission failed: $name" }
            println("YOLO_PREPARED_MEDIA_CASE_PASS $name")
        }
        println("YOLO_PREPARED_MEDIA_CONTRACT_PASS cases=31 native_calls=0")
    }
}
