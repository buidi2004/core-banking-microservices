import CoreVideo
import Foundation

internal struct IosCardQualityMetrics {
    let sharpnessScore: Double
    let glareRatio: Double
}

internal struct IosOcrTextLine {
    let text: String
    /// Normalized top coordinate in top-down image space (0 = top, 1 = bottom).
    let top: CGFloat
    /// Normalized left coordinate in top-down image space (0 = left, 1 = right).
    let left: CGFloat
}

/// Evaluates ROI sharpness, glare ratio, and reading-order OCR lines for iOS CCCD auto-scanning.
internal enum IosCardQualityAnalyzer {

    static func analyzePixelBuffer(_ pixelBuffer: CVPixelBuffer) -> IosCardQualityMetrics {
        let width = CVPixelBufferGetWidth(pixelBuffer)
        let height = CVPixelBufferGetHeight(pixelBuffer)
        guard width >= 16, height >= 16 else {
            return IosCardQualityMetrics(sharpnessScore: 0.0, glareRatio: 0.0)
        }

        CVPixelBufferLockBaseAddress(pixelBuffer, .readOnly)
        defer { CVPixelBufferUnlockBaseAddress(pixelBuffer, .readOnly) }

        guard let baseAddress = CVPixelBufferGetBaseAddress(pixelBuffer) else {
            return IosCardQualityMetrics(sharpnessScore: 0.0, glareRatio: 0.0)
        }

        let bytesPerRow = CVPixelBufferGetBytesPerRow(pixelBuffer)
        let ptr = baseAddress.assumingMemoryBound(to: UInt8.self)

        let startX = max(2, min(width - 4, Int(Double(width) * 0.12)))
        let endX = max(startX + 2, min(width - 2, Int(Double(width) * 0.88)))
        let startY = max(2, min(height - 4, Int(Double(height) * 0.20)))
        let endY = max(startY + 2, min(height - 2, Int(Double(height) * 0.80)))
        let step = max(2, min(width, height) / 240)

        @inline(__always)
        func lumaAt(x: Int, y: Int) -> Int {
            let offset = y * bytesPerRow + x * 4
            let b = Int(ptr[offset])
            let g = Int(ptr[offset + 1])
            let r = Int(ptr[offset + 2])
            return (77 * r + 150 * g + 29 * b) >> 8
        }

        var gradSum = 0.0
        var glareCount = 0
        var sampleCount = 0

        var y = startY
        while y < endY {
            var x = startX
            while x < endX {
                let c = lumaAt(x: x, y: y)
                let right = lumaAt(x: x + 1, y: y)
                let down = lumaAt(x: x, y: y + 1)
                let left = lumaAt(x: x - 1, y: y)
                let up = lumaAt(x: x, y: y - 1)
                let lap = abs(4 * c - left - right - up - down)
                let edge = abs(c - right) + abs(c - down)
                gradSum += Double(lap + edge)
                if c >= 250 {
                    glareCount += 1
                }
                sampleCount += 1
                x += step
            }
            y += step
        }

        guard sampleCount > 0 else {
            return IosCardQualityMetrics(sharpnessScore: 0.0, glareRatio: 0.0)
        }
        let avgEnergy = gradSum / Double(sampleCount)
        let glareRatio = Double(glareCount) / Double(sampleCount)
        let sharpness = min(1000.0, max(0.0, avgEnergy * 6.0))
        return IosCardQualityMetrics(sharpnessScore: sharpness, glareRatio: glareRatio)
    }

    /// Sorts Vision OCR lines into top-to-bottom, left-to-right reading order.
    /// Callers pass `top = 1.0 - visionBoundingBox.maxY` because Vision origin is bottom-left.
    static func sortOcrLines(_ lines: [IosOcrTextLine]) -> [String] {
        return lines
            .compactMap { item -> IosOcrTextLine? in
                let trimmed = item.text.trimmingCharacters(in: .whitespacesAndNewlines)
                return trimmed.isEmpty ? nil : IosOcrTextLine(text: trimmed, top: item.top, left: item.left)
            }
            .sorted { a, b in
                if abs(a.top - b.top) > 0.012 {
                    return a.top < b.top
                }
                return a.left < b.left
            }
            .map { $0.text }
    }
}
