/// The lines of a table of contents, with the parts of each chapter under it.
public struct ContentsTree: Equatable, Sendable {
    /// The number of the line.
    public let index: Int
    public var parts: [ContentsTree] = []

    /// A line that skips a level goes one level down only.
    public static func trees(_ levels: [Int]) -> [ContentsTree] { trees(levels, in: levels.indices) }

    private static func trees(_ levels: [Int], in range: Range<Int>) -> [ContentsTree] {
        var out: [ContentsTree] = [], at = range.lowerBound
        while at < range.upperBound {
            let end = levels[(at + 1)..<range.upperBound].firstIndex { $0 <= levels[at] } ?? range.upperBound
            out.append(ContentsTree(index: at, parts: trees(levels, in: (at + 1)..<end)))
            at = end
        }
        return out
    }
}
