import Foundation

/// Resizes pictures bit for bit like Pillow, the library that prepared the pages the model was trained on.
/// The width comes first, also where Pillow 13 would begin with the height.
public enum Resampler: Sendable {
    case bicubic, lanczos

    private var support: Double { self == .bicubic ? 2 : 3 }

    private func weight(_ value: Double) -> Double {
        let x = abs(value)
        switch self {
        case .bicubic:
            let a = -0.5
            if x < 1 { return ((a + 2) * x - (a + 3)) * x * x + 1 }
            return x < 2 ? (((x - 5) * x + 8) * x - 4) * a : 0
        case .lanczos:
            guard x < 3 else { return 0 }
            return Self.sinc(value) * Self.sinc(value / 3)
        }
    }

    private static func sinc(_ x: Double) -> Double { x == 0 ? 1 : sin(x * .pi) / (x * .pi) }

    private struct Weights { var first: [Int], count: [Int], values: [Int32], stride: Int }
    private static let bits = 22

    private func weights(from old: Int, to new: Int) -> Weights {
        let scale = Double(old) / Double(new), spread = max(1, scale), reach = support * spread
        let stride = Int(reach.rounded(.up)) * 2 + 1
        var out = Weights(first: [], count: [], values: [Int32](repeating: 0, count: new * stride), stride: stride)
        for i in 0..<new {
            let center = (Double(i) + 0.5) * scale
            let first = max(0, Int(center - reach + 0.5)), end = min(old, Int(center + reach + 0.5))
            var values = (first..<end).map { weight((Double($0) - center + 0.5) * (1 / spread)) }
            let sum = values.reduce(0, +)
            if sum != 0 { for k in values.indices { values[k] /= sum } }
            for (k, value) in values.enumerated() {
                let fixed = value * Double(1 << Self.bits)
                out.values[i * stride + k] = Int32(value < 0 ? fixed - 0.5 : fixed + 0.5)
            }
            out.first.append(first)
            out.count.append(end - first)
        }
        return out
    }

    public func resized(_ image: RGBImage, width: Int, height: Int) -> RGBImage {
        var image = image
        if width != image.width { image = across(image, to: width) }
        if height != image.height { image = down(image, to: height) }
        return image
    }

    private func across(_ image: RGBImage, to width: Int) -> RGBImage {
        let w = weights(from: image.width, to: width), old = image.width, height = image.height
        let out = [UInt8](unsafeUninitializedCapacity: width * height * 3) { out, count in
            image.pixels.withUnsafeBufferPointer { p in
                w.values.withUnsafeBufferPointer { values in
                    for y in 0..<height {
                        for x in 0..<width {
                            var r: Int32 = 1 << (Self.bits - 1), g = r, b = r
                            var at = (y * old + w.first[x]) * 3
                            for k in x * w.stride..<x * w.stride + w.count[x] {
                                r &+= Int32(p[at]) &* values[k]
                                g &+= Int32(p[at + 1]) &* values[k]
                                b &+= Int32(p[at + 2]) &* values[k]
                                at += 3
                            }
                            let to = (y * width + x) * 3
                            out[to] = Self.byte(r)
                            out[to + 1] = Self.byte(g)
                            out[to + 2] = Self.byte(b)
                        }
                    }
                }
            }
            count = width * height * 3
        }
        return RGBImage(width: width, height: height, pixels: out)
    }

    private func down(_ image: RGBImage, to height: Int) -> RGBImage {
        let w = weights(from: image.height, to: height), row = image.width * 3
        var sums = [Int32](repeating: 0, count: row)
        let out = [UInt8](unsafeUninitializedCapacity: row * height) { out, count in
            image.pixels.withUnsafeBufferPointer { p in
                sums.withUnsafeMutableBufferPointer { sums in
                    for y in 0..<height {
                        for x in 0..<row { sums[x] = 1 << (Self.bits - 1) }
                        for k in 0..<w.count[y] {
                            let value = w.values[y * w.stride + k], from = (w.first[y] + k) * row
                            for x in 0..<row { sums[x] &+= Int32(p[from + x]) &* value }
                        }
                        for x in 0..<row { out[y * row + x] = Self.byte(sums[x]) }
                    }
                }
            }
            count = row * height
        }
        return RGBImage(width: image.width, height: height, pixels: out)
    }

    private static func byte(_ sum: Int32) -> UInt8 { UInt8(truncatingIfNeeded: min(255, max(0, sum >> Int32(bits)))) }
}
