import Foundation

/// The rules of Mon spelling, applied to everything the model reads. They are the same as in `monocr/text.py` of the
/// mon-ocr project: change both together, because the model was trained on text that follows them.
public enum SpellingRules {
    private static let invisible: Set<UInt32> = [0x200B, 0x200C, 0x200D, 0x2060, 0xFEFF, 0xAD]
    private static let sign =
        "[\\u102b-\\u103e\\u1056-\\u1059\\u105e-\\u1060\\u1062-\\u1064\\u1067-\\u106d\\u1071-\\u1074\\u1082-\\u108d\\u108f\\u109a-\\u109d]"
    private static let doubleSign = Pattern("(\(sign))\\1+")
    private static let spaces = Pattern("[\\u00a0\\u2000-\\u200a\\u202f\\u205f\\u3000\\t ]+")
    private static let burmeseFinal = Pattern("\\u105a(?=\\u1037\\u103a|\\u103a[\\u1037\\u1038])")
    /// Letters and the signs written on them: everything in the Myanmar block except digits, ၊ and ။
    private static let letter = "[\\u1000-\\u103f\\u104c-\\u108f\\u109a-\\u109f]"
    private static let latin = "[A-Za-z\\u00c0-\\u00d6\\u00d8-\\u00f6\\u00f8-\\u024f]"
    private static let touching = Pattern(
        "(?<=\(letter))(?=\\(|\(latin))|(?<=\\))(?=\(letter))|(\(latin)[0-9]*)(?=\(letter))")
    private static let manyLines = Pattern("\\n{3,}")

    /// One line of Mon text, with one spelling for each syllable.
    public static func normalize(_ line: String) -> String {
        // The composed form puts the marks of a syllable in one order (dot below before asat, for example).
        var text = String(scalars: line.composed.unicodeScalars.filter { !invisible.contains($0.value) })
        text = text.replacingExactly("\u{1025}\u{102e}", with: "\u{1026}")
        // Medial ha is stored before asat; the composed form does not reorder these two.
        text = text.replacingExactly("\u{103a}\u{103e}", with: "\u{103e}\u{103a}")
        text = ordered(text)
        // The same mark twice in a row is always an error.
        text = doubleSign.replacing(in: text) { $0.groups[1] ?? "" }
        text = text.replacingExactly("**", with: "").replacingExactly("__", with: "")
        // Mon JHA is one letter: JA + medial YA is its look-alike spelling.
        text = text.replacingExactly("\u{1007}\u{103b}", with: "\u{105b}")
        text = fixWaAndZero(text)
        text = spacing(LanguageJudge.burmeseLetters(burmeseNga(text)))
        return spaces.replacing(in: text) { _ in " " }.trimmed
    }

    private static let medialAfterE = Pattern("\\u1031([\\u103b-\\u103e\\u105e-\\u1060]+)")
    private static let asatBeforeO = Pattern("\\u103a(\\u1031[\\u102b\\u102c])")
    private static let asatInO = Pattern("\\u1031\\u103a([\\u102b\\u102c])")
    private static let asatAfterE = Pattern("\\u1031\\u103a(?![\\u102b\\u102c])")

    /// The marks of a syllable in one order, because words that look the same are other words for a computer.
    ///
    /// With AA the asat comes last: စှော် is medial, E, AA, asat. Without AA it comes before E: ရှ်ေ is medial, asat, E. That is
    /// how Mon is typed and how the model was trained, and fonts on the Mac draw a dotted circle when the asat follows E.
    public static func ordered(_ text: String) -> String {
        guard text.unicodeScalars.contains("\u{1031}") else { return text }
        var text = medialAfterE.replacing(in: text) { ($0.groups[1] ?? "") + "\u{1031}" }
        text = asatBeforeO.replacing(in: text) { ($0.groups[1] ?? "") + "\u{103a}" }
        text = asatInO.replacing(in: text) { "\u{1031}" + ($0.groups[1] ?? "") + "\u{103a}" }
        return asatAfterE.replacing(in: text) { _ in "\u{103a}\u{1031}" }
    }

    /// The rules above for a text of many lines, with one blank line between paragraphs.
    public static func clean(_ text: String) -> String {
        let lines = tidy(text).allLines.map(normalize).joined(separator: "\n")
        return manyLines.replacing(in: lines) { _ in "\n\n" }.trimmed
    }

    /// One order for vowel signs that look the same either way (AI after AA, not before), and a plain hyphen.
    static func tidy(_ text: String) -> String {
        text.replacingExactly("\u{1032}\u{102b}", with: "\u{102b}\u{1032}")
            .replacingExactly("\u{1032}\u{102c}", with: "\u{102c}\u{1032}")
            .replacingExactly("\u{2212}", with: "-")
    }

    /// NGA with asat and a tone mark is always Burmese: Mon has no dot below or visarga after a final NGA.
    static func burmeseNga(_ text: String) -> String {
        burmeseFinal.replacing(in: text) { _ in "\u{1004}" }
    }

    /// One space between Mon or Burmese letters and a bracket or an English word that touches them.
    /// Digits and punctuation stay attached: ၁(က), (၁)။
    static func spacing(_ text: String) -> String {
        touching.replacing(in: text) { ($0.groups[1] ?? "") + " " }
    }

    private static let wa: Unicode.Scalar = "\u{101d}", zero: Unicode.Scalar = "\u{1040}"

    private static func isSign(_ c: UInt32) -> Bool {
        switch c {
        case 0x102B...0x103E, 0x1056...0x1059, 0x105E...0x1060, 0x1062...0x1064, 0x1067...0x106D, 0x1071...0x1074,
            0x1082...0x108D, 0x108F, 0x109A...0x109D:
            true
        default: false
        }
    }

    private static func isLetterOrSign(_ c: UInt32) -> Bool {
        (0x1000...0x109F).contains(c) && !(0x1040...0x1049).contains(c) && !(0x1090...0x1099).contains(c)
    }

    /// The letter WA and the digit ZERO look the same: decide from the neighbours.
    ///
    /// - followed by a vowel sign, medial or asat: WA (a letter carries marks, a digit never does)
    /// - next to a digit 1-9, also through other WA or ZERO: ZERO
    /// - next to a Myanmar letter or mark: WA
    /// - otherwise, such as alone in brackets: unchanged
    static func fixWaAndZero(_ text: String) -> String {
        let old = Array(text.unicodeScalars)
        guard old.contains(where: { $0 == wa || $0 == zero }) else { return text }
        var new = old
        func isEither(_ i: Int) -> Bool { old[i] == wa || old[i] == zero }
        func isDigit(_ i: Int) -> Bool { old.indices.contains(i) && (0x1041...0x1049).contains(old[i].value) }
        for i in old.indices where isEither(i) {
            let next = i + 1 < old.count ? old[i + 1].value : 0
            if isSign(next) {
                new[i] = wa
                continue
            }
            var left = i - 1, right = i + 1
            while left >= 0, isEither(left) { left -= 1 }
            while right < old.count, isEither(right) { right += 1 }
            if isDigit(left) || isDigit(right) {
                new[i] = zero
            } else if i > 0 && isLetterOrSign(old[i - 1].value) || isLetterOrSign(next) {
                new[i] = wa
            }
        }
        return String(scalars: new)
    }
}
