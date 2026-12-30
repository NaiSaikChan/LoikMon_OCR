import Foundation

/// Page numbers as people write them: "1-3, 5". Digits may be Burmese.
public enum PageRange {
    private static let part = Pattern("^\\s*([0-9]{1,7})\\s*(?:-\\s*([0-9]{1,7})\\s*)?$")

    /// 0-9 for the digits of any script.
    static func plainDigits(_ text: String) -> String {
        String(scalars: text.unicodeScalars.map { scalar in
            guard scalar.properties.generalCategory == .decimalNumber, let value = scalar.properties.numericValue else { return scalar }
            return Unicode.Scalar(UInt8(48 + Int(value)))
        })
    }

    /// The chosen pages in order, or nil when the text is not understood. An empty text means all pages.
    public static func pages(in text: String, of last: Int) -> [Int]? {
        let written = plainDigits(text).replacing("–", with: "-").replacing("—", with: "-").replacing("၊", with: ",")
            .trimmingCharacters(in: CharacterSet(charactersIn: ", \t\n"))
        guard !written.isEmpty else { return Array(1...max(1, last)) }
        var pages: Set<Int> = []
        for piece in written.components(separatedBy: ",") {
            guard let match = part.matches(in: piece).first, let a = match.groups[1].flatMap({ Int($0) }) else { return nil }
            let b = match.groups[2].flatMap { Int($0) } ?? a
            guard 1 <= a, a <= b, b <= last else { return nil }
            pages.formUnion(a...b)
        }
        return pages.sorted()
    }

    public static func text(for pages: some Sequence<Int>) -> String {
        var ranges: [(Int, Int)] = []
        for page in pages.sorted() {
            if let last = ranges.last, last.1 == page - 1 { ranges[ranges.count - 1].1 = page } else { ranges.append((page, page)) }
        }
        return ranges.map { $0 == $1 ? "\($0)" : "\($0)-\($1)" }.joined(separator: ", ")
    }
}
