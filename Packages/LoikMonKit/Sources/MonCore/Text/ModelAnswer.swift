import Foundation

/// Turns the HTML that the model writes into the text of a page.
public enum ModelAnswer {
    private static let lineBreak = Pattern("<br\\s*/?>")
    private static let blockEnd = Pattern("</(p|h\\d|div|tr)>")
    private static let tag = Pattern("<[^>]+>")
    private static let entity = Pattern("&(#[xX][0-9a-fA-F]{1,6}|#[0-9]{1,7}|[A-Za-z]+[0-9]*);")
    private static let names: [String: String] = [
        "amp": "&", "lt": "<", "gt": ">", "quot": "\"", "apos": "'", "nbsp": "\u{a0}", "copy": "©", "reg": "®", "trade": "™",
        "ndash": "–", "mdash": "—", "hellip": "…", "lsquo": "‘", "rsquo": "’", "ldquo": "“", "rdquo": "”", "laquo": "«",
        "raquo": "»", "bull": "•", "middot": "·", "times": "×", "divide": "÷", "deg": "°", "plusmn": "±", "sect": "§",
        "para": "¶", "frac12": "½", "frac14": "¼", "frac34": "¾", "sup1": "¹", "sup2": "²", "sup3": "³", "larr": "←",
        "rarr": "→", "uarr": "↑", "darr": "↓", "ensp": "\u{2002}", "emsp": "\u{2003}", "thinsp": "\u{2009}", "shy": "\u{ad}",
        "eacute": "é", "egrave": "è", "agrave": "à", "ccedil": "ç", "ntilde": "ñ", "uuml": "ü", "ouml": "ö", "auml": "ä",
        "minus": "\u{2212}", "check": "✓", "infin": "∞", "ne": "≠", "le": "≤", "ge": "≥", "asymp": "≈",
    ]

    /// A blank line between paragraphs, `<br>` as a line break, tables as `| a | b |`, spelling by the Mon rules.
    public static func text(from answer: String) -> String {
        var text = lineBreak.replacing(in: TextTable.fromHTML(answer)) { _ in "\n" }
        text = blockEnd.replacing(in: text) { _ in "\n\n" }
        text = tag.replacing(in: text) { _ in "" }
        return SpellingRules.clean(unescaped(text))
    }

    static func unescaped(_ text: String) -> String {
        entity.replacing(in: text) { match in
            let whole = match.groups[0] ?? "", name = match.groups[1] ?? ""
            guard name.hasPrefix("#") else { return names[name] ?? whole }
            let digits = name.dropFirst()
            let number = digits.lowercased().hasPrefix("x") ? UInt32(digits.dropFirst(), radix: 16) : UInt32(digits)
            return number.flatMap(Unicode.Scalar.init).map { String($0) } ?? whole
        }
    }

    /// The paragraphs of a text: blank lines stand between them.
    public static func paragraphs(of text: String) -> [String] {
        paragraphBreak.split(text).map { $0.trimmingCharacters(in: ["\n"]) }.filter { !$0.trimmed.isEmpty }
    }
    private static let paragraphBreak = Pattern("\\n\\s*\\n")
}
