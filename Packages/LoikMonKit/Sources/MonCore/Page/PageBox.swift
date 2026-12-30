import Foundation

/// A rectangle on a page, in thousandths of its width and height. Stored as `[x0, y0, x1, y1]`.
public struct PageBox: Hashable, Sendable, Codable {
    public var x0: Int
    public var y0: Int
    public var x1: Int
    public var y1: Int

    public init(_ x0: Int, _ y0: Int, _ x1: Int, _ y1: Int) {
        (self.x0, self.y0, self.x1, self.y1) = (x0, y0, x1, y1)
    }

    /// The box between two corners in any order, kept on the page.
    public init(corner a: (x: Double, y: Double), corner b: (x: Double, y: Double)) {
        func limit(_ v: Double) -> Int { Int((min(1, max(0, v)) * 1000).rounded()) }
        self.init(limit(min(a.x, b.x)), limit(min(a.y, b.y)), limit(max(a.x, b.x)), limit(max(a.y, b.y)))
    }

    public init(from decoder: any Decoder) throws {
        var values = try decoder.unkeyedContainer()
        self.init(try values.decode(Int.self), try values.decode(Int.self), try values.decode(Int.self), try values.decode(Int.self))
    }

    public func encode(to encoder: any Encoder) throws {
        var values = encoder.unkeyedContainer()
        try values.encode(contentsOf: [x0, y0, x1, y1])
    }

    public var width: Int { x1 - x0 }
    public var height: Int { y1 - y0 }
    var area: Int { width * height }
    var isValid: Bool { 0 <= x0 && x0 < x1 && x1 <= 1000 && 0 <= y0 && y0 < y1 && y1 <= 1000 }

    /// How much of this box lies inside another one, from 0 to 1.
    func share(in other: PageBox) -> Double {
        let w = min(x1, other.x1) - max(x0, other.x0), h = min(y1, other.y1) - max(y0, other.y0)
        return w > 0 && h > 0 && area > 0 ? Double(w * h) / Double(area) : 0
    }
}
