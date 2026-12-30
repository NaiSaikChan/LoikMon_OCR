import Foundation

/// Splits Mon and Burmese, which have no spaces between words, into pieces the size of a syllable.
public enum Syllables {
    /// A break is allowed before a consonant, an independent vowel, a digit or a section mark, unless it is stacked
    /// (after U+1039) or closes the syllable before it (followed by U+103A or U+1039).
    private static func canStart(_ c: UInt32) -> Bool {
        switch c {
        case 0x1000...0x102A, 0x103F...0x1055, 0x105A...0x105D: true
        default: false
        }
    }

    /// Whether the letter at `i` starts a syllable.
    private static func starts(_ scalars: some RandomAccessCollection<UInt32>, at i: Int) -> Bool {
        let at = { (offset: Int) in scalars[scalars.index(scalars.startIndex, offsetBy: offset)] }
        guard canStart(at(i)) else { return false }
        let next = i + 1 < scalars.count ? at(i + 1) : 0
        return next != 0x103A && next != 0x1039 && (i == 0 || at(i - 1) != 0x1039)
    }

    public static func split(_ text: String) -> [String] {
        let scalars = Array(text.unicodeScalars), values = scalars.map(\.value)
        var out: [String] = [], start = 0
        for i in scalars.indices where i > start && starts(values, at: i) {
            out.append(String(scalars: scalars[start..<i]))
            start = i
        }
        if start < scalars.count { out.append(String(scalars: scalars[start...])) }
        return out
    }

    /// Whether a line may end before this place, counted in UTF-16. macOS does not know Mon, and breaks inside syllables.
    public static func allowsBreak(before place: Int, in text: NSString) -> Bool {
        guard place > 0, place < text.length, canBeInside(UInt32(text.character(at: place))) else { return true }
        let first = max(0, place - 1), near = (first..<min(text.length, place + 2)).map { UInt32(text.character(at: $0)) }
        return starts(near, at: place - first) || !isMyanmar(near[0])
    }

    /// The same text with invisible marks (word joiners) that keep each syllable on one line.
    public static func keptTogether(_ text: String) -> String {
        let scalars = Array(text.unicodeScalars), values = scalars.map(\.value)
        var out = String.UnicodeScalarView()
        for i in scalars.indices {
            if i > 0, canStart(values[i]), isMyanmar(values[i - 1]), values[i - 1] != 0x1039, !starts(values, at: i) { out.append("\u{2060}") }
            out.append(scalars[i])
        }
        return String(out)
    }

    /// The text in pieces, and which of them are syllables that a program could break inside.
    static func breakable(_ text: String) -> [(text: String, isBreakable: Bool)] {
        var out: [(text: String, isBreakable: Bool)] = []
        func add(_ part: String, _ isBreakable: Bool) {
            if let last = out.last, !last.isBreakable, !isBreakable { out[out.count - 1].text += part } else { out.append((part, isBreakable)) }
        }
        var rest = text.unicodeScalars[...]
        while let first = rest.first {
            let isWord = canBeInside(first.value), run = rest.prefix { canBeInside($0.value) == isWord }
            for part in isWord ? split(String(run)) : [String(run)] {
                add(part, isWord && part.unicodeScalars.dropFirst().contains { canStart($0.value) })
            }
            rest = rest[run.endIndex...]
        }
        return out
    }

    private static func isMyanmar(_ c: UInt32) -> Bool { (0x1000...0x109F).contains(c) }
    /// Letters and signs, but not the section marks, after which a line may end.
    private static func canBeInside(_ c: UInt32) -> Bool { isMyanmar(c) && !(0x104A...0x104F).contains(c) }
}
