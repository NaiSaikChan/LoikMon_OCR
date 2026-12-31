import Foundation

/// Finds the printed table of contents of a book, and where each of its titles begins in the text.
///
/// The titles are compared with the paragraphs by their letters, because both were read from pictures and may differ a
/// little. The printed page numbers help to decide: how far they are from the pages of the file is seen from the titles
/// that are found without doubt.
struct ContentsFinder {
    struct Page: Sendable {
        let key: PageKey
        /// The number of the page in all files of the document, also counting the pages that were not chosen.
        let number: Int
        let blocks: [TextBlock]
    }

    /// Where a chapter begins.
    struct Start: Equatable, Sendable {
        let key: PageKey
        /// Nil: the title is not in the text of this page.
        let block: Int?
        let title: String
        var level = 1
        /// The paragraph goes on after its title, so it is no heading.
        var isRunIn = false
    }

    struct Result: Equatable, Sendable {
        /// The pages of the table itself.
        var pages: [PageKey] = []
        var starts: [Start] = []
        /// Titles whose place is not known.
        var missing: [String] = []
    }

    private struct Paragraph { let page: Int, block: Int, keys: [TitleKey], runIn: [TitleKey], isHeading: Bool, isHeader: Bool }
    private struct Candidate { let page: Int, block: Int, likeness: Double, isRunIn: Bool, isHeading: Bool, isHeader: Bool }
    private struct Entry { var title: String, page: Int?, candidates: [Candidate] = [] }

    private static let sure = 0.85, least = 0.68
    private static let longest = 220  // letters of a title
    /// A title in the first line of its paragraph: "Title။ ။ The text".
    private static let runIn = Pattern("^([^။\\n]{2,220})။\\s+။\\s*\\S")

    private let pages: [Page]
    private var contents: Range<Int> = 0..<0
    private var paragraphs: [Paragraph] = []

    static func find(in pages: [Page]) -> Result {
        var finder = ContentsFinder(pages: pages)
        return finder.result()
    }

    private init(pages: [Page]) { self.pages = pages }

    private mutating func result() -> Result {
        let (range, found) = Self.contents(of: pages)
        guard !range.isEmpty else { return Result() }
        contents = range
        paragraphs = pages.indices.filter { !range.contains($0) }.flatMap(titles)
        var entries = separated(found)
        for i in entries.indices { entries[i].candidates = candidates(for: entries[i].title) }

        let shift = Shifts(front: shift(of: entries, isFront: true), text: shift(of: entries, isFront: false)), chosen = path(through: entries, shift)
        // A few titles that happen to be somewhere do not make a table of contents.
        guard chosen.count(where: { $0 != nil }) >= max(2, entries.count / 4) else { return Result() }
        return starts(entries, chosen, shift)
    }

    // MARK: The table

    /// The first table in the book. Some books have it at the end.
    private static func contents(of pages: [Page]) -> (Range<Int>, [ContentsEntry]) {
        let front = Array(pages.indices.prefix(60)), back = pages.indices.dropFirst(60).suffix(20)
        for first in front + back {
            let page = ContentsPage(pages[first].blocks)
            guard page.isContents else { continue }
            var entries = page.entries, last = first
            while last + 1 < pages.count, case let next = ContentsPage(pages[last + 1].blocks), next.continues(after: entries.last { $0.page != nil }?.page ?? 0) {
                entries += next.entries
                last += 1
            }
            return (first..<(last + 1), entries)
        }
        return (0..<0, [])
    }

    /// A line without a page number is a title of its own when the book has it, or else the start of the next title.
    private func separated(_ entries: [ContentsEntry]) -> [Entry] {
        entries.flatMap { entry -> [Entry] in
            var out: [Entry] = [], rest: [String] = []
            for line in entry.above {
                if candidates(for: line).contains(where: { $0.likeness >= Self.sure }) {
                    (out, rest) = (out + [Entry(title: line, page: nil)], [])
                } else {
                    rest.append(line)
                }
            }
            let whole = (rest + [entry.title]).joined(separator: " ")
            let isWhole = rest.isEmpty || best(whole) > best(entry.title)
            return out + [Entry(title: isWhole ? whole : entry.title, page: entry.page)]
        }
    }

    private func best(_ title: String) -> Double { candidates(for: title).map(\.likeness).max() ?? 0 }

    // MARK: Titles in the text

    /// The paragraphs of a page that can be a title. A title can also be the first line, or go on in the next paragraph.
    private func titles(on page: Int) -> [Paragraph] {
        let blocks = pages[page].blocks
        return blocks.indices.compactMap { i in
            let block = blocks[i]
            // Without letters it only separates, as "* * *" does.
            guard !block.isPicture, block.text.unicodeScalars.contains(where: \.properties.isAlphabetic), TextTable.rows(of: block.text) == nil else { return nil }
            var texts = [block.text]
            if let end = block.text.firstIndex(of: "\n") { texts.append(String(block.text[..<end])) }
            if block.text.letterCount < 80, i + 1 < blocks.count, !blocks[i + 1].isPicture { texts.append(block.text + " " + blocks[i + 1].text) }
            let keys = Self.keys(texts), runIn = Self.keys(Self.runIn.matches(in: block.text).first?.groups[1].map { [$0] } ?? [])
            return keys.isEmpty && runIn.isEmpty ? nil : Paragraph(page: page, block: i, keys: keys, runIn: runIn, isHeading: block.isHeading, isHeader: block.place.label == "Page-Header")
        }
    }

    /// Also without the page number beside them, and without their own number.
    private static func keys(_ texts: [String]) -> [TitleKey] {
        var texts = texts
        texts += texts.compactMap(PrintedPage.cut)
        texts += texts.compactMap(TitleKey.withoutNumber)
        return texts.filter { $0.letterCount <= longest }.map(TitleKey.init)
    }

    private func candidates(for title: String) -> [Candidate] {
        let short = TitleKey.withoutNumber(title), whole = [title, short].compactMap(\.self)
        var keys = [(key: TitleKey(title), less: 0.0)]
        if let short { keys.append((TitleKey(short), 0.03)) }
        keys += whole.compactMap(TitleKey.withoutRemark).map { (TitleKey($0), 0.08) }
        let all = paragraphs.compactMap { paragraph -> Candidate? in
            func most(_ others: [TitleKey]) -> Double {
                keys.reduce(0) { most, key in others.reduce(most) { max($0, key.key.likeness(to: $1, least: Self.least) - key.less) } }
            }
            let whole = most(paragraph.keys), runIn = most(paragraph.runIn), likeness = max(whole, runIn)
            return likeness > 0 ? Candidate(page: paragraph.page, block: paragraph.block, likeness: likeness, isRunIn: runIn > whole, isHeading: paragraph.isHeading, isHeader: paragraph.isHeader) : nil
        }
        // A title at the top of every page: the chapter begins with the first one.
        .reduce(into: (kept: [Candidate](), last: -9)) { out, candidate in
            let goesOn = candidate.isHeader && candidate.page - out.last <= 2
            if !goesOn { out.kept.append(candidate) }
            out.last = candidate.page
        }.kept
        return Array(all.sorted { ($0.likeness + ($0.isHeading ? 0.1 : 0)) > ($1.likeness + ($1.isHeading ? 0.1 : 0)) }.prefix(24)).sorted { ($0.page, $0.block) < ($1.page, $1.block) }
    }

    // MARK: Page numbers

    /// How a printed page number becomes the number of a page in the file.
    private struct Shift {
        let by: Double
        /// 0.5 when each picture shows two pages.
        let scale: Double
        /// The share of titles that agree.
        let trust: Double
        func number(of page: Int) -> Double { Double(page < 0 ? page - PrintedPage.front : page) * scale + by }
    }

    /// The letters of the first pages and the numbers of the others are counted separately.
    private struct Shifts {
        let front: Shift?, text: Shift?
        subscript(_ page: Int) -> Shift? { page < 0 ? front : text }
    }

    private func shift(of all: [Entry], isFront: Bool) -> Shift? {
        let entries = all.filter { $0.page.map { ($0 < 0) == isFront } ?? false }
        var best: Shift?, most = 1.0
        for scale in [1.0, 0.5] {
            var votes: [Int: Double] = [:], voters = 0
            for entry in entries {
                guard let printed = entry.page.map({ $0 < 0 ? $0 - PrintedPage.front : $0 }) else { continue }
                let sure = entry.candidates.filter { $0.likeness >= Self.sure }
                guard !sure.isEmpty else { continue }
                voters += 1
                for by in Set(sure.map { Int((Double(pages[$0.page].number) - Double(printed) * scale).rounded(.down)) }) {
                    votes[by, default: 0] += 1 / Double(sure.count)
                }
            }
            guard let (by, count) = votes.max(by: { ($0.value, -abs($0.key)) < ($1.value, -abs($1.key)) }) else { continue }
            let near = count + (votes[by - 1] ?? 0) / 2 + (votes[by + 1] ?? 0) / 2
            if near > most { (best, most) = (Shift(by: Double(by) + (scale == 1 ? 0 : 0.5), scale: scale, trust: near / Double(voters)), near) }
        }
        return best
    }

    // MARK: One place for each title

    private func score(_ candidate: Candidate, of entry: Entry, _ shifts: Shifts) -> Double {
        var score = candidate.likeness - 0.5 + (candidate.isHeading ? 0.15 : 0)
        if let page = entry.page, let shift = shifts[page] {
            let far = abs(Double(pages[candidate.page].number) - shift.number(of: page))
            score += far <= 1 ? 0.3 : far <= 3 ? 0 : -min(0.6, far * 0.05) * min(1, shift.trust * 1.5)
        } else if candidate.likeness < Self.sure {
            score -= 0.15
        }
        return score
    }

    /// The best places that are in the same order as the titles.
    private func path(through entries: [Entry], _ shift: Shifts) -> [Candidate?] {
        struct Step { let entry: Int, candidate: Candidate, total: Double, before: Int? }
        var steps: [Step] = []
        for (i, entry) in entries.enumerated() {
            let earlier = steps.indices
            for candidate in entry.candidates {
                let own = score(candidate, of: entry, shift)
                guard own > 0 else { continue }
                var before: Int?, most = 0.0
                for j in earlier where steps[j].total > most && (steps[j].candidate.page, steps[j].candidate.block) < (candidate.page, candidate.block) {
                    (before, most) = (j, steps[j].total)
                }
                steps.append(Step(entry: i, candidate: candidate, total: own + most, before: before))
            }
        }
        var out = [Candidate?](repeating: nil, count: entries.count), at = steps.indices.max { steps[$0].total < steps[$1].total }
        while let i = at {
            out[steps[i].entry] = steps[i].candidate
            at = steps[i].before
        }
        return out
    }

    /// A title that is not in the text, for example because it is part of a picture, goes to the page that the table
    /// names, when the page numbers can be trusted.
    private func starts(_ entries: [Entry], _ chosen: [Candidate?], _ shifts: Shifts) -> Result {
        var out = Result(pages: contents.map { pages[$0].key })
        for (i, entry) in entries.enumerated() {
            if let candidate = chosen[i] {
                out.starts.append(Start(key: pages[candidate.page].key, block: candidate.block, title: entry.title, isRunIn: candidate.isRunIn))
                continue
            }
            let before = chosen[..<i].last { $0 != nil } ?? nil, after = chosen[(i + 1)...].first { $0 != nil } ?? nil
            if let printed = entry.page, let shift = shifts[printed], shift.trust >= 0.6, shift.scale == 1,
                let page = pages.firstIndex(where: { $0.number == Int(shift.number(of: printed)) }), !contents.contains(page),
                before.map({ $0.page < page }) ?? true, after.map({ $0.page > page }) ?? true, out.starts.last?.key != pages[page].key
            {
                out.starts.append(Start(key: pages[page].key, block: nil, title: entry.title))
            } else {
                out.missing.append(entry.title)
            }
        }
        return out
    }
}
