import Foundation

/// Finds the running header and footer of each page of a book: page numbers, book titles, chapter names.
///
/// Nothing is read here. A line at the top or bottom edge belongs to the header or footer when its picture comes back
/// at the same height on pages nearby, or when it is as short as a page number and other pages have one there too.
enum Margins {
    static let height = 1000  // pages are compared at this height in pixels
    static let near = 6  // pages before and after that a page is compared with
    private static let top = 0.16, bottom = 0.84  // headers end above, footers start below
    private static let same = 0.6, sameShort = 0.72  // short words look alike more easily
    private static let wide = 0.07, narrow = 0.1  // a title is at least, a page number at most this share of the width
    private static let short = 0.18
    private static let level = 14.0  // pixels that a page number may move up or down from page to page
    private static let shiftY = 30, shiftX = 45  // the same for a title, which is also compared by its shape

    typealias Body = PageBody

    /// Whether a title in this line comes back on two other pages, or a page number stands here on half of them.
    /// One page is not enough: a verse or a table can start two pages with the same line.
    private static func isRepeated(_ page: InkMap, _ line: Range<Int>, _ others: [InkMap]) -> Bool {
        let width = Double(page.width)
        let a = max(0, line.lowerBound - 1), b = min(page.height, line.upperBound + 1)
        let pieces = page.parts(of: line)
        for piece in pieces where Double(piece.count) >= wide * width {
            let picture = BitPicture(page, rows: a..<b, columns: piece)
            let needed = Double(piece.count) >= short * width ? same : sameShort
            var times = 0
            for other in others {
                let rows = max(0, a - shiftY)..<max(max(0, a - shiftY), min(other.height, b + shiftY))
                let columns = max(0, piece.lowerBound - shiftX)..<max(max(0, piece.lowerBound - shiftX), min(other.width, piece.upperBound + shiftX))
                let area = BitPicture(other, rows: rows, columns: columns)
                if area.count > 0, picture.likeness(in: area) >= needed { times += 1 }
                if times >= min(2, others.count) { return true }
            }
        }
        if pieces.isEmpty || pieces.count > 2 || pieces.contains(where: { Double($0.count) > narrow * width })
            || Double(b - a) > Double(page.height) * 0.035
        {
            return false
        }
        let middle = Double(a + b) / 2
        let same = others.count { other in
            other.lines(in: max(0, a - 40)..<min(other.height, b + 40)).contains { found in
                guard abs(Double(found.lowerBound + found.upperBound) / 2 - middle) <= level else { return false }
                let parts = other.parts(of: found)
                return (1...2).contains(parts.count) && parts.allSatisfy { Double($0.count) <= narrow * Double(other.width) }
            }
        }
        return Double(same) >= max(2, Double(others.count) / 2)
    }

    private static func body(_ page: InkMap, _ others: [InkMap]) -> Body {
        let height = Double(page.height), found = page.lines()
        func ink(_ line: Range<Int>) -> Int { page.count(rows: line, columns: 0..<page.width) }
        func cut(_ edge: [Range<Int>], isTop: Bool) -> Double {
            var kept: Int?, skipped = 0
            for (i, line) in edge.enumerated() {
                if isTop ? Double(line.upperBound) > top * height : Double(line.lowerBound) < bottom * height { break }
                if isRepeated(page, line, others) {
                    if Double(skipped) > Double(ink(line)) * 0.5 { break }  // real text lies outside of it
                    (kept, skipped) = (i, 0)
                } else {
                    skipped += ink(line)
                }
            }
            guard let kept else { return isTop ? 0 : 1 }
            let line = edge[kept], inner = kept + 1 < edge.count ? edge[kept + 1] : nil
            if isTop { return (Double(line.upperBound) + (inner.map { Double(min($0.lowerBound - line.upperBound, 30)) / 2 } ?? 2)) / height }
            return (Double(line.lowerBound) - (inner.map { Double(min(line.lowerBound - $0.upperBound, 30)) / 2 } ?? 2)) / height
        }
        let body = Body(top: cut(found, isTop: true), bottom: cut(found.reversed(), isTop: false))
        return body.top < body.bottom ? body : .whole
    }

    /// The bodies of the wanted pages. `pages` also has their neighbours, `height` pixels high.
    static func bodies(of wanted: [Int], in pages: [Int: InkMap]) -> [Int: Body] {
        let full = pages.filter { !$0.value.isEmpty }
        let numbers = full.keys.sorted()
        return Dictionary(uniqueKeysWithValues: wanted.map { n in
            guard let page = full[n] else { return (n, .whole) }
            return (n, body(page, numbers.filter { $0 != n && abs($0 - n) <= near }.compactMap { full[$0] }))
        })
    }
}
