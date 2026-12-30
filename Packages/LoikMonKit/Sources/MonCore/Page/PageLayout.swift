import Foundation

/// A block that the model sees on a page: what it is, where it is, and about how many characters it has.
public struct LayoutBlock: Codable, Equatable, Sendable {
    public var label: String
    public var box: PageBox
    public var count: Int

    public init(label: String, box: PageBox, count: Int) {
        (self.label, self.box, self.count) = (label, box, count)
    }

    static let pictures: Set<String> = ["Image", "Picture", "Figure"]
    var hasText: Bool { !Self.pictures.contains(label) }
}

/// Finds which paragraph is printed in which block. The model lists the blocks of a page without their text, so the
/// two lists are compared in reading order, by their lengths.
enum PageLayout {
    private static let entry = Pattern(
        "\"label\":\\s*\"([^\"]+)\",\\s*\"bbox\":\\s*\"(\\d{1,6}) (\\d{1,6}) (\\d{1,6}) (\\d{1,6})\",\\s*\"count\":\\s*(\\d{1,9})")
    private static let long = 350  // characters
    private static let notFound = 0.25  // cost of a paragraph without a box, or a box without a paragraph
    private static let extra = 0.18  // cost of each paragraph or box beyond the first in one match
    private static let steps = [(1, 1)] + (2...12).map { ($0, 1) } + (2...4).map { (1, $0) }

    static func blocks(from answer: String) -> [LayoutBlock] {
        entry.matches(in: answer).compactMap { match in
            let n = match.groups.dropFirst(2).compactMap { $0.flatMap { Int($0) } }
            guard n.count == 5, let label = match.groups[1] else { return nil }
            let box = PageBox(n[0], n[1], n[2], n[3])
            return box.isValid ? LayoutBlock(label: label, box: box, count: n[4]) : nil
        }
    }

    /// The pictures among the blocks. One inside another is left out, and so are specks.
    static func pictures(in blocks: [LayoutBlock]) -> [(index: Int, box: PageBox)] {
        let all = blocks.enumerated().filter { !$1.hasText && $1.box.width >= 15 && $1.box.height >= 10 }.map { (index: $0, box: $1.box) }
        return all.filter { one in
            !all.contains { $0.index != one.index && one.box.share(in: $0.box) > 0.8 && ($0.box.area, one.index) > (one.box.area, $0.index) }
        }
    }

    /// The number of characters in each block, when the page has `total` characters.
    ///
    /// The model counts short blocks well, but long ones badly. So the size of the box decides there, and wherever the
    /// box is far too large for the count.
    static func sizes(_ blocks: [LayoutBlock], total: Int) -> [Int] {
        let density = Double(total) / Double(max(1, blocks.reduce(0) { $0 + $1.box.area }))
        return blocks.map { block in
            let byArea = Int((Double(block.box.area) * density).rounded(.toNearestOrEven))
            return block.count >= long || byArea > long && byArea > 2 * block.count ? byArea : block.count
        }
    }

    /// For each paragraph, by its length, the boxes it is printed in, by their character counts. Matches never cross.
    /// One box may hold several paragraphs, and one paragraph may continue in the next box, such as the next column.
    static func match(lengths: [Int], counts: [Int]) -> [[Int]] {
        struct Way { var cost: Double, i: Int, j: Int, matched: Bool }
        func far(_ a: Int, _ b: Int) -> Double { Double(abs(a - b)) / Double(a + b + 20) }
        let n = lengths.count, m = counts.count
        let lengthSums = lengths.reduce(into: [0]) { $0.append($0.last! + $1) }
        let countSums = counts.reduce(into: [0]) { $0.append($0.last! + $1) }
        var best = [[Way]](repeating: [Way](repeating: Way(cost: 0, i: 0, j: 0, matched: false), count: m + 1), count: n + 1)
        for i in 0...n {
            for j in 0...m where i + j > 0 {
                var way = Way(cost: .infinity, i: 0, j: 0, matched: false)
                func consider(_ cost: Double, _ a: Int, _ b: Int, _ matched: Bool) {
                    if cost < way.cost { way = Way(cost: cost, i: a, j: b, matched: matched) }
                }
                if i > 0 { consider(best[i - 1][j].cost + notFound, i - 1, j, false) }
                if j > 0 { consider(best[i][j - 1].cost + notFound, i, j - 1, false) }
                for (a, b) in steps where a <= i && b <= j {
                    let cost = far(lengthSums[i] - lengthSums[i - a], countSums[j] - countSums[j - b]) + extra * Double(a + b - 2)
                    consider(best[i - a][j - b].cost + cost, i - a, j - b, true)
                }
                best[i][j] = way
            }
        }
        var out = [[Int]](repeating: [], count: n), i = n, j = m
        while i + j > 0 {
            let way = best[i][j]
            if way.matched { for k in way.i..<i { out[k] = Array(way.j..<j) } }
            (i, j) = (way.i, way.j)
        }
        return out
    }
}
