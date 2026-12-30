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

    public static func split(_ text: String) -> [String] {
        let scalars = Array(text.unicodeScalars)
        var out: [String] = [], start = 0
        for i in scalars.indices where i > start && canStart(scalars[i].value) {
            let next = i + 1 < scalars.count ? scalars[i + 1].value : 0
            guard next != 0x103A, next != 0x1039, scalars[i - 1].value != 0x1039 else { continue }
            out.append(String(scalars: scalars[start..<i]))
            start = i
        }
        if start < scalars.count { out.append(String(scalars: scalars[start...])) }
        return out
    }
}
