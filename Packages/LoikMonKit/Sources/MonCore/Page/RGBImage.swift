import Foundation

/// A picture with three bytes for each pixel, row by row from the top.
public struct RGBImage: Sendable, Equatable {
    public let width: Int
    public let height: Int
    public var pixels: [UInt8]

    public init(width: Int, height: Int, pixels: [UInt8]) {
        precondition(width > 0 && height > 0 && pixels.count == width * height * 3)
        (self.width, self.height, self.pixels) = (width, height, pixels)
    }

    public var gray: GrayImage {
        let gray = [UInt8](unsafeUninitializedCapacity: width * height) { out, count in
            pixels.withUnsafeBufferPointer { p in
                for i in 0..<width * height {
                    let sum = Int(p[i * 3]) * 19595 + Int(p[i * 3 + 1]) * 38470 + Int(p[i * 3 + 2]) * 7471 + 0x8000
                    out[i] = UInt8(sum >> 16)
                }
            }
            count = width * height
        }
        return GrayImage(width: width, height: height, pixels: gray)
    }

    public init(_ gray: GrayImage) {
        self.init(width: gray.width, height: gray.height, pixels: gray.pixels.flatMap { [$0, $0, $0] })
    }

    /// The part from (x0, y0) up to, not including, (x1, y1). At least one pixel is left.
    public func cropped(x0: Int, y0: Int, x1: Int, y1: Int) -> RGBImage {
        let left = min(max(0, x0), width - 1), top = min(max(0, y0), height - 1)
        let right = min(max(left + 1, x1), width), bottom = min(max(top + 1, y1), height)
        guard (left, top, right, bottom) != (0, 0, width, height) else { return self }
        var out: [UInt8] = []
        out.reserveCapacity((right - left) * (bottom - top) * 3)
        for y in top..<bottom { out += pixels[(y * width + left) * 3..<(y * width + right) * 3] }
        return RGBImage(width: right - left, height: bottom - top, pixels: out)
    }

    /// Turned clockwise by 0, 90, 180 or 270 degrees.
    public func turned(_ degrees: Int) -> RGBImage {
        guard [90, 180, 270].contains(degrees) else { return self }
        let w = degrees == 180 ? width : height, h = degrees == 180 ? height : width
        let out = [UInt8](unsafeUninitializedCapacity: w * h * 3) { out, count in
            pixels.withUnsafeBufferPointer { p in
                for y in 0..<h {
                    for x in 0..<w {
                        let (sx, sy) = degrees == 90 ? (y, height - 1 - x) : degrees == 180 ? (width - 1 - x, height - 1 - y) : (width - 1 - y, x)
                        let from = (sy * width + sx) * 3, to = (y * w + x) * 3
                        out[to] = p[from]
                        out[to + 1] = p[from + 1]
                        out[to + 2] = p[from + 2]
                    }
                }
            }
            count = w * h * 3
        }
        return RGBImage(width: w, height: h, pixels: out)
    }
}
