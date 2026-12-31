import Foundation

/// The letters of a title, for comparing the table of contents with the text. Spaces, punctuation, and the look-alikes
/// that are easily mixed up in reading do not count.
struct TitleKey: Equatable, Sendable {
    let letters: [UInt32]
    /// How often each letter comes, for a quick look before the slow one.
    private let counts: [UInt8]

    private static let looks: [UInt32: UInt32] = [0x105A: 0x1004, 0x1040: 0x101D, 0x1033: 0x102F, 0x1034: 0x1030]
    private static let number = Pattern("^\\W*(?:[0-9]{1,3}|[A-Za-z\\u1000-\\u1021\\u105A-\\u105D](?=\\W*[.။)]))\\W+")

    init(_ text: String) {
        let text = PageRange.plainDigits(SpellingRules.ordered(StyledPiece.plain(text).composed)).lowercased()
        letters = text.unicodeScalars.compactMap { scalar in
            let kind = scalar.properties.generalCategory
            guard scalar.properties.isAlphabetic || kind == .decimalNumber || kind == .nonspacingMark || kind == .spacingMark else { return nil }
            return Self.looks[scalar.value] ?? scalar.value
        }
        var counts = [UInt8](repeating: 0, count: 64)
        for letter in letters where counts[Int(letter % 64)] < .max { counts[Int(letter % 64)] += 1 }
        self.counts = counts
    }

    /// The title without "၁။" or "(a)" in front of it.
    static func withoutNumber(_ text: String) -> String? {
        let plain = PageRange.plainDigits(text)
        guard let match = number.matches(in: plain).first, match.range.length < plain.utf16Length else { return nil }
        return text.part(match.range.length, text.utf16Length)
    }

    private static let remark = Pattern("\\s*\\([^()]*\\)\\W*$")

    /// The title without "(...)" at its end.
    static func withoutRemark(_ text: String) -> String? {
        let short = remark.replacing(in: text) { _ in "" }
        return short.letterCount > 3 && short != text ? short : nil
    }

    /// 1 for the same letters, and 0 when it is below `least`.
    func likeness(to other: TitleKey, least: Double) -> Double {
        let a = letters, b = other.letters, longer = max(a.count, b.count)
        guard min(a.count, b.count) > 1 else { return 0 }
        let most = Int(Double(longer) * (1 - least))
        guard longer - min(a.count, b.count) <= most else { return 0 }
        var extra = 0
        for (x, y) in zip(counts, other.counts) where x > y { extra += Int(x - y) }
        guard extra <= most else { return 0 }
        var row = Array(0...b.count)
        for i in a.indices {
            var corner = row[0], best = i + 1
            row[0] = i + 1
            for j in b.indices {
                let new = min(row[j + 1] + 1, row[j] + 1, corner + (a[i] == b[j] ? 0 : 1))
                (corner, row[j + 1]) = (row[j + 1], new)
                best = min(best, new)
            }
            if best > most { return 0 }
        }
        let score = 1 - Double(row[b.count]) / Double(longer)
        return score >= least ? score : 0
    }
}
