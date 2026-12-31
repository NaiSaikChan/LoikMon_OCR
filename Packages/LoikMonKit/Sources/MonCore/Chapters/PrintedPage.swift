import Foundation

/// The page numbers that a book prints. The pages before the text often have letters or Roman numbers.
enum PrintedPage {
    /// Added to the number of a letter, so that these pages come before page 1.
    static let front = -1000

    private static let letters = Array("ကခဂဃၚစဆဇၛညဋဌဍဎဏတထဒဓနပဖဗဘမယရလဝသဟဠၜအၝ".unicodeScalars)
    private static let sameLetters: [Unicode.Scalar: Unicode.Scalar] = ["င": "ၚ", "ဈ": "ၛ", "ဉ": "ည"]
    private static let roman: [Character: Int] = ["i": 1, "v": 5, "x": 10, "l": 50, "c": 100]
    /// A letter that stands alone at the start or the end of a line, as beside the title at the top of a page.
    private static let atEdge = Pattern("^\\s*(?:[0-9]{1,4}|[\\u1000-\\u1021\\u105A-\\u105D]|[ivxl]{1,6})\\s+(?=\\S)|(?<=\\S)\\s+(?:[0-9]{1,4}|[\\u1000-\\u1021\\u105A-\\u105D]|[ivxl]{1,6})\\s*$")

    /// `text`: digits as 0-9, a letter, or a Roman number. In print, the digit 7 is often the letter ရ, and 0 the letter ဝ.
    static func number(_ text: String) -> Int? {
        let digits = text.replacing("ရ", with: "7").replacing("ဝ", with: "0")
        if let number = Int(digits) { return number }
        let scalars = Array(text.unicodeScalars)
        if scalars.count == 1, let i = letters.firstIndex(of: sameLetters[scalars[0]] ?? scalars[0]) { return front + i + 1 }
        let values = text.lowercased().compactMap { roman[$0] }
        guard !values.isEmpty, values.count == text.count else { return nil }
        return front + zip(values, values.dropFirst() + [0]).reduce(0) { $0 + ($1.0 < $1.1 ? -$1.0 : $1.0) }
    }

    /// A line without the page number beside it, or nil when it has none. Digits have the same length in every script.
    static func cut(from line: String) -> String? {
        let plain = PageRange.plainDigits(line), matches = atEdge.matches(in: plain)
        guard !matches.isEmpty else { return nil }
        var from = 0, to = line.utf16Length
        for match in matches { if match.range.location == 0 { from = match.range.length } else { to = match.range.location } }
        return from < to ? line.part(from, to) : nil
    }
}
