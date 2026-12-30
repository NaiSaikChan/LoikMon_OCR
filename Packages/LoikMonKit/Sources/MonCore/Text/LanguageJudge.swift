import Foundation

/// Is a word Mon or Burmese? Needed because fonts draw some letters of the two languages the same or nearly so.
///
/// The model was trained mostly on Mon, so it writes Burmese words with Mon letters: သၚ် for သင်, လီု for လို, ပြဳ for ပြီ.
/// This puts the Burmese letters back, but only in words that are clearly Burmese. Mon words never change.
///
/// The decision comes from syllables.json: for each syllable, how much more often it is found in Mon than in Burmese
/// text (natural logarithm), counted in the two Wikipedias.
enum LanguageJudge {
    private static let word = Pattern("[\\u1000-\\u103f\\u104c-\\u108f]+")
    /// Letters and stacks that Burmese does not have. MON NGA and MON II are left out: they are what is to be decided.
    private static let monOnly = Pattern("[\\u1028\\u1034\\u1035\\u105b-\\u1060]|\\u1039[\\u105a\\u1002\\u100d\\u1017\\u1007]")
    private static let candidate = Pattern("[\\u105a\\u1033]|\\u102e\\u102f")
    private static let languageSwitch = Pattern("[=(/)]")
    /// How much the evidence must favour Burmese before a word is changed.
    private static let sure = 5.0
    /// Cost of changing the language from one word to the next.
    private static let change = 4.0

    private static let table: [String: Double] = {
        guard let url = Bundle.module.url(forResource: "syllables", withExtension: "json"),
            let data = try? Data(contentsOf: url),
            let table = try? JSONDecoder().decode([String: Double].self, from: data)
        else { preconditionFailure("syllables.json is missing from the app") }
        // Many people type the asat too early, so the table has some syllables twice.
        return Dictionary(table.map { (SpellingRules.ordered($0), $1) }) { abs($0) > abs($1) ? $0 : $1 }
    }()

    private static func toBurmese(_ word: String) -> String {
        word.replacingExactly("\u{102e}\u{102f}", with: "\u{102d}\u{102f}")
            .replacingExactly("\u{105a}", with: "\u{1004}")
            .replacingExactly("\u{1033}", with: "\u{102e}")
    }

    /// Above 0: Mon, below 0: Burmese. The letters that the model mixes up count as equal.
    private static func evidence(_ word: String) -> Double {
        Syllables.split(toBurmese(word)).reduce(0) { $0 + (table[$1] ?? 0) }
    }

    /// How much a word says about the next one. A dictionary changes the language at = and at brackets.
    private static func between(_ gap: String) -> Double {
        languageSwitch.found(in: gap) ? 0 : gap.trimmed.isEmpty ? change : change / 2
    }

    /// Evidence that reaches each word from the words before it, at most the cost of a change.
    private static func before(_ own: [Double], _ costs: [Double]) -> [Double] {
        var out: [Double] = [], sum = 0.0
        for (i, evidence) in own.enumerated() {
            if i > 0 { sum = max(-costs[i - 1], min(costs[i - 1], sum)) }
            out.append(sum)
            sum += evidence
        }
        return out
    }

    /// Mon NGA, MON II and II + U in clearly Burmese words become the Burmese letters.
    static func burmeseLetters(_ line: String) -> String {
        guard candidate.found(in: line) else { return line }
        let words = word.matches(in: line)
        let texts = words.map { $0.groups[0] ?? "" }
        let own = texts.map(evidence)
        let costs = zip(words, words.dropFirst()).map { a, b in
            between(line.part(a.range.location + a.range.length, b.range.location))
        }
        let left = before(own, costs)
        let right = Array(before(own.reversed(), costs.reversed()).reversed())
        var out = "", end = 0
        for (i, match) in words.enumerated() {
            let score = left[i] + own[i] + right[i]
            out += line.part(end, match.range.location)
            out += score <= -sure && !monOnly.found(in: texts[i]) ? toBurmese(texts[i]) : texts[i]
            end = match.range.location + match.range.length
        }
        return out + line.part(end, line.utf16Length)
    }
}
