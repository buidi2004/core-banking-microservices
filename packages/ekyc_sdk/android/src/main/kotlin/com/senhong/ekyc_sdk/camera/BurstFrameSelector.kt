package com.senhong.ekyc_sdk.camera

internal data class BurstCandidate(
    val jpegBytes: ByteArray,
    val width: Int,
    val height: Int,
    val qualityScore: Double,
    val sensorTimestampNs: Long?,
    val exposureTimeNs: Long?,
    val iso: Int?,
    val frameSha256: String = CameraAttestationCollector.sha256Hex(jpegBytes),
)

internal data class BurstSelectionResult(
    val best: BurstCandidate,
    val burstExtras: List<BurstCandidate>,
    val totalCandidatesSeen: Int,
)

/**
 * Collects neutral burst frames and selects top-K sharpest/best-lit candidates within payload budget.
 */
internal class BurstFrameSelector(
    private val maxCandidates: Int = 12,
    private val maxTotalBytes: Int = 4_500_000,
) {
    private val candidates = mutableListOf<BurstCandidate>()
    private var totalSeen = 0

    @Synchronized
    fun clear() {
        candidates.clear()
        totalSeen = 0
    }

    @Synchronized
    fun add(candidate: BurstCandidate) {
        if (candidate.jpegBytes.isEmpty()) return
        totalSeen++
        candidates.add(candidate)
        if (candidates.size > maxCandidates) {
            val minIdx = candidates.indices.minByOrNull { candidates[it].qualityScore } ?: 0
            candidates.removeAt(minIdx)
        }
    }

    @Synchronized
    fun size(): Int = candidates.size

    @Synchronized
    fun selectBestAndBurst(maxBurstExtras: Int = 2): BurstSelectionResult? {
        if (candidates.isEmpty()) return null
        val sorted = candidates.sortedWith(
            compareByDescending<BurstCandidate> { it.qualityScore }
                .thenByDescending { it.sensorTimestampNs ?: 0L },
        )
        val best = sorted.first()
        var usedBytes = best.jpegBytes.size
        val extras = mutableListOf<BurstCandidate>()
        for (i in 1 until sorted.size) {
            if (extras.size >= maxBurstExtras) break
            val c = sorted[i]
            if (c.frameSha256 == best.frameSha256) continue
            if (usedBytes + c.jpegBytes.size <= maxTotalBytes) {
                extras.add(c)
                usedBytes += c.jpegBytes.size
            }
        }
        return BurstSelectionResult(
            best = best,
            burstExtras = extras,
            totalCandidatesSeen = totalSeen,
        )
    }
}
