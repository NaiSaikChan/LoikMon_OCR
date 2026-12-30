import Foundation

/// A regular expression that looks at code points, not at whole characters as Swift's own `Regex` does. Mon signs are
/// combining marks, so most of the spelling rules are about parts of one character.
struct Pattern: @unchecked Sendable {  // NSRegularExpression cannot change after it was made
    private let expression: NSRegularExpression

    init(_ pattern: String, options: NSRegularExpression.Options = []) {
        do {
            expression = try NSRegularExpression(pattern: pattern, options: options)
        } catch {
            preconditionFailure("Pattern \(pattern): \(error)")
        }
    }

    struct Match {
        let range: NSRange
        /// The groups of the pattern; nil for a group that took no part. Index 0 is the whole match.
        let groups: [String?]
    }

    func matches(in text: String) -> [Match] {
        let whole = text as NSString
        return expression.matches(in: text, range: NSRange(location: 0, length: whole.length)).map { result in
            Match(range: result.range, groups: (0..<result.numberOfRanges).map {
                let range = result.range(at: $0)
                return range.location == NSNotFound ? nil : whole.substring(with: range)
            })
        }
    }

    func found(in text: String) -> Bool {
        expression.firstMatch(in: text, range: NSRange(location: 0, length: (text as NSString).length)) != nil
    }

    func matchesAll(of text: String) -> Bool {
        let length = (text as NSString).length
        return expression.matches(in: text, range: NSRange(location: 0, length: length)).contains { $0.range.length == length }
    }

    func replacing(in text: String, with replace: (Match) -> String) -> String {
        let found = matches(in: text)
        guard !found.isEmpty else { return text }
        let whole = text as NSString
        var out = "", at = 0
        for match in found {
            out += whole.substring(with: NSRange(location: at, length: match.range.location - at))
            out += replace(match)
            at = match.range.location + match.range.length
        }
        return out + whole.substring(from: at)
    }

    /// The pieces between the matches.
    func split(_ text: String) -> [String] {
        let whole = text as NSString
        var out: [String] = [], at = 0
        for match in matches(in: text) {
            out.append(whole.substring(with: NSRange(location: at, length: match.range.location - at)))
            at = match.range.location + match.range.length
        }
        return out + [whole.substring(from: at)]
    }
}
