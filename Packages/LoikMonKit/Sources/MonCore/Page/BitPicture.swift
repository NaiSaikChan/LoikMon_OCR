import Foundation

/// A small black and white picture with 64 pixels in each word, to compare many places quickly.
struct BitPicture {
    let width: Int
    let height: Int
    private let words: Int
    private var bits: [UInt64]
    private(set) var count = 0

    /// Strokes are made thicker, so that a small shift between two scans matters less.
    init(_ ink: InkMap, rows: Range<Int>, columns: Range<Int>) {
        width = columns.count
        height = rows.count
        words = (width + 63) / 64 + 1
        bits = [UInt64](repeating: 0, count: words * height)
        func on(_ x: Int, _ y: Int) -> Bool { ink.isInk[(y + rows.lowerBound) * ink.width + x + columns.lowerBound] }
        for y in 0..<height {
            for x in 0..<width where on(x, y) || y > 0 && on(x, y - 1) || x > 0 && on(x - 1, y) {
                bits[y * words + x / 64] |= 1 << UInt64(x % 64)
                count += 1
            }
        }
    }

    /// Best correlation of this picture with any place in a larger one, from -1 to 1.
    func likeness(in area: BitPicture) -> Double {
        guard area.width >= width, area.height >= height, count > 0 else { return 0 }
        let size = Double(width * height), mine = Double(count)
        let spread = max(mine - mine * mine / size, 1e-6)
        let last = width % 64 == 0 ? UInt64.max : (1 << UInt64(width % 64)) - 1, full = (width + 63) / 64
        var best = -1.0
        for dx in 0...area.width - width {
            let skip = dx / 64, shift = UInt64(dx % 64)
            for dy in 0...area.height - height {
                var both = 0, there = 0
                for y in 0..<height {
                    let row = (y + dy) * area.words + skip
                    for k in 0..<full {
                        var word = area.bits[row + k] >> shift
                        if shift > 0, skip + k + 1 < area.words { word |= area.bits[row + k + 1] << (64 - shift) }
                        if k == full - 1 { word &= last }
                        there += word.nonzeroBitCount
                        both += (word & bits[y * words + k]).nonzeroBitCount
                    }
                }
                let s = Double(there)
                best = max(best, (Double(both) - s * mine / size) / (max(s - s * s / size, 1e-6) * spread).squareRoot())
            }
        }
        return best
    }
}
