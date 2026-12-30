import Foundation

/// Where something is printed on a page, one bit for each pixel.
struct InkMap: Sendable {
    let width: Int
    let height: Int
    private(set) var isInk: [Bool]

    init(width: Int, height: Int, isInk: [Bool]) {
        (self.width, self.height, self.isInk) = (width, height, isInk)
    }

    /// Finds the print on white and on yellowed paper.
    init(_ gray: GrayImage) {
        let paper = gray.percentile(0.5), noise = gray.percentile(0.9) - paper
        let limit = paper - max(50, 2.5 * noise)
        var ink = gray.pixels.map { Double($0) < limit }
        let side = Int(Double(gray.width) * 0.03), edge = Int(Double(gray.height) * 0.006)
        for y in 0..<gray.height {  // shadows at the edges of a scan
            for x in 0..<gray.width where x < side || x >= gray.width - side || y < edge || y >= gray.height - edge {
                ink[y * gray.width + x] = false
            }
        }
        self.init(width: gray.width, height: gray.height, isInk: ink)
    }

    var isEmpty: Bool { !isInk.contains(true) }

    func count(rows: Range<Int>, columns: Range<Int>) -> Int {
        var sum = 0
        for y in rows { for x in columns where isInk[y * width + x] { sum += 1 } }
        return sum
    }

    func rowCounts() -> [Int] { (0..<height).map { count(rows: $0..<$0 + 1, columns: 0..<width) } }

    /// For each of these columns, how many of the rows have ink.
    func columnCounts(rows: Range<Int>) -> [Int] {
        var out = [Int](repeating: 0, count: width)
        for y in rows { for x in 0..<width where isInk[y * width + x] { out[x] += 1 } }
        return out
    }

    /// Stretches of true, joined when at most `gap` apart.
    static func runs(_ on: [Bool], gap: Int) -> [Range<Int>] {
        var out: [Range<Int>] = []
        for i in on.indices where on[i] {
            if let last = out.last, i - last.upperBound <= gap { out[out.count - 1] = last.lowerBound..<i + 1 } else { out.append(i..<i + 1) }
        }
        return out
    }

    /// The rows of each printed line. Specks of dirt are left out.
    func lines(in rows: Range<Int>? = nil) -> [Range<Int>] {
        let rows = rows ?? 0..<height
        let counts = rows.map { count(rows: $0..<$0 + 1, columns: 0..<width) }
        return Self.runs(counts.map { $0 >= 3 }, gap: 3)
            .filter { $0.count >= 5 && counts[$0].reduce(0, +) >= 14 }
            .map { $0.lowerBound + rows.lowerBound..<$0.upperBound + rows.lowerBound }
    }

    /// The columns of the pieces of a line that stand apart, such as a title and a page number.
    func parts(of line: Range<Int>) -> [Range<Int>] {
        Self.runs(columnCounts(rows: line).map { $0 > 0 }, gap: Int(Double(width) * 0.035))
            .filter { count(rows: line, columns: $0) >= 10 }
    }
}
