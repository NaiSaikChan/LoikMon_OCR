import Foundation

/// A picture with one byte for each pixel, 0 is black.
public struct GrayImage: Sendable, Equatable {
    public let width: Int
    public let height: Int
    public var pixels: [UInt8]

    public init(width: Int, height: Int, pixels: [UInt8]) {
        precondition(pixels.count == width * height)
        (self.width, self.height, self.pixels) = (width, height, pixels)
    }

    /// The value below which this share of the pixels lies, between two values where needed.
    func percentile(_ share: Double) -> Double {
        var histogram = [Int](repeating: 0, count: 256)
        for pixel in pixels { histogram[Int(pixel)] += 1 }
        func value(at rank: Int) -> Double {
            var seen = 0
            for (level, count) in histogram.enumerated() {
                seen += count
                if seen > rank { return Double(level) }
            }
            return 255
        }
        let place = Double(pixels.count - 1) * share, low = Int(place)
        let a = value(at: low), b = value(at: min(pixels.count - 1, low + 1))
        return a + (b - a) * (place - Double(low))
    }
}
