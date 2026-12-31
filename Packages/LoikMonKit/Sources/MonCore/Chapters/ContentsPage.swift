import Foundation

/// Reads a page as a table of contents: which titles it lists, and with which page numbers.
struct ContentsPage {
    private(set) var entries: [ContentsEntry] = []
    /// The page says that it is a table of contents.
    private(set) var isNamed = false
    private var lineCount = 0

    /// Whether titles with page numbers fill the page. The word alone says nothing: some books print it on every page,
    /// as a link back to the table.
    var isContents: Bool {
        let count = entries.count { $0.page != nil }
        guard count >= (isNamed ? 2 : 5), isInOrder else { return false }
        return Double(count) >= (isNamed ? 0.3 : 0.6) * Double(lineCount)
    }

    /// Whether the table of the page before goes on here. `last`: the page number at its end.
    func continues(after last: Int) -> Bool {
        let count = entries.count { $0.page != nil }
        return count >= 1 && isInOrder && (entries.firstNonNil(\.page) ?? 0) >= last && Double(count) >= 0.4 * Double(lineCount)
    }

    private var isInOrder: Bool {
        let pages = entries.compactMap(\.page)
        return Double(zip(pages, pages.dropFirst()).count { $0 <= $1 }) >= 0.7 * Double(pages.count - 1)
    }

    // MARK: Lines

    private static let name = Pattern("^\\W*(မာတိကာ|အမာတိကာ|table of contents|contents?|index)\\W*$", options: .caseInsensitive)
    private static let leader = "[\\s.…·‥•_=>~*\\-–—:၊။]"
    private static let number = "(?:[0-9][0-9ရဝ]{0,3}|[ရဝ]{1,2}[0-9]{1,2})"
    /// "Title ..... 12", also with a range of pages. The digits are plain here.
    private static let numbered = Pattern("^(.*?\\S)\(leader)+(\(number))(?:\\s*[-–—]\\s*\(number))?\\W*$")
    /// Page numbers that are letters need more than a space before them.
    private static let lettered = Pattern("^(.*?\\S)\\s*[.…·‥•_=>~*\\-–—]\\s*([\\u1000-\\u1021\\u105A-\\u105D]|[ရဝ]{2,3}|[ivxl]{1,6})\\W*$", options: .caseInsensitive)
    /// Several of them can be read as one line.
    private static let inside = Pattern("(\\S.*?)\\s*(?:[.…·‥_=>\\-–—]{3,}|…)\\s*(\(number))(?=\\s|$)")
    private static let bare = Pattern("^\\W*(\(number))(?:\\s*[-–—]\\s*\(number))?\\W*$")
    private static let ends = Pattern("^\(leader)*(.*?)[\\s.…·‥•_=>~*\\-–—:]*$")
    /// The number after these is their own, not the one of a page.
    private static let counted = Pattern("^\\W*(unit|chapter|part|lesson|story|section|volume|book|appendix|အခန်း|အပိုင်း|သင်ခန်းစာ|တွဲ|ပိုင်|ခဏ်|ဝဂ်|အဆက်)\\s*$", options: .caseInsensitive)
    private static let count = Pattern("^\\W*([0-9]{1,3})\\W*$")

    init(_ blocks: [TextBlock]) {
        var pending: [String] = [], numbers: [Int] = []
        for block in blocks where !block.isPicture {
            for line in Self.lines(of: block) {
                let plain = PageRange.plainDigits(line)
                if Self.name.found(in: PrintedPage.cut(from: plain) ?? plain) {
                    isNamed = true
                    continue
                }
                if ["Page-Header", "Page-Footer"].contains(block.place.label) { continue }
                lineCount += 1
                if let number = Self.bare.matches(in: plain).first?.groups[1].flatMap(PrintedPage.number) {
                    // Under its title, or in a column of its own.
                    if pending.isEmpty { lineCount -= 1 }
                    numbers.append(number)
                    if numbers.count == 1, pending.count == 1 {
                        entries.append(ContentsEntry(title: pending[0], page: number))
                        (pending, numbers) = ([], [])
                    }
                    continue
                }
                if !numbers.isEmpty { Self.pair(&pending, &numbers, into: &entries) }
                let found = Self.titles(in: line, plain)
                if found.isEmpty {
                    if line.letterCount > 1 { pending.append(Self.tidy(line)) }
                    continue
                }
                lineCount += found.count - 1
                for var entry in found {
                    // "၂၂။" begins a title, and the lines after it belong to it.
                    if TitleKey.withoutNumber(entry.title) == nil, let start = pending.lastIndex(where: { TitleKey.withoutNumber($0) != nil }) {
                        entry.title = (pending[start...] + [entry.title]).joined(separator: " ")
                        pending.removeSubrange(start...)
                    }
                    (entry.above, pending) = (pending, [])
                    entries.append(entry)
                }
            }
        }
        Self.pair(&pending, &numbers, into: &entries)
        entries += pending.map { ContentsEntry(title: $0) }
    }

    /// Titles in one column, and as many page numbers in the next one.
    private static func pair(_ titles: inout [String], _ numbers: inout [Int], into entries: inout [ContentsEntry]) {
        if !numbers.isEmpty, titles.count >= numbers.count {
            let rest = titles.count - numbers.count  // the first ones have no number
            for (i, title) in titles.enumerated() { entries.append(ContentsEntry(title: title, page: i < rest ? nil : numbers[i - rest])) }
            titles = []
        }
        numbers = []
    }

    private static func lines(of block: TextBlock) -> [String] {
        let text = StyledPiece.plain(block.text).replacing("&ldot;", with: ".")  // how the model writes some dots
        guard let rows = TextTable.rows(of: text) else { return text.allLines.map(\.trimmed).filter { !$0.isEmpty } }
        return rows.map { row in
            var cells = row.map(\.trimmed).filter { !$0.isEmpty }
            // The first column counts the chapters.
            if cells.count > 2, count.found(in: PageRange.plainDigits(cells[0])), cells[0].unicodeScalars.last?.properties.numericType != nil {
                cells[0] += cells[0].unicodeScalars.allSatisfy(\.isASCII) ? "." : "။"
            }
            return cells.joined(separator: " ")
        }
        .filter { !$0.isEmpty }
    }

    /// `plain` is the same line with plain digits, which have the same length in UTF-16.
    private static func titles(in line: String, _ plain: String) -> [ContentsEntry] {
        let several = inside.matches(in: plain)
        let matches = several.count > 1 ? several : [numbered, lettered].lazy.map { $0.matches(in: plain) }.first { !$0.isEmpty } ?? []
        return matches.compactMap { match in
            guard let title = match.groups[1], let page = match.groups[2].flatMap(PrintedPage.number) else { return nil }
            let own = tidy(line.part(match.range.location, match.range.location + title.utf16Length))
            if counted.found(in: own), !line.contains(own + "  "), !line.contains("...") { return nil }
            return own.unicodeScalars.contains { $0.properties.isAlphabetic } ? ContentsEntry(title: own, page: page) : nil
        }
    }

    private static func tidy(_ title: String) -> String {
        StyledPiece.oneLine(ends.matches(in: title).first?.groups[1] ?? title)
    }
}
