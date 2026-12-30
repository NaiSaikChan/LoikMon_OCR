import Foundation

extension Unicode.Scalar {
    var isSpace: Bool { properties.isWhitespace || (0x1C...0x1F).contains(value) }
}

extension String {
    init(scalars: some Sequence<Unicode.Scalar>) {
        var view = String.UnicodeScalarView()
        view.append(contentsOf: scalars)
        self.init(view)
    }

    /// Replaces code points exactly. The usual way treats different spellings of one character as equal.
    func replacingExactly(_ what: String, with by: String) -> String {
        replacingOccurrences(of: what, with: by, options: .literal)
    }

    /// The parts between each place where these code points stand.
    func components(separatedByExactly what: String) -> [String] {
        let whole = self as NSString
        var out: [String] = [], at = 0
        while true {
            let found = whole.range(of: what, options: .literal, range: NSRange(location: at, length: whole.length - at))
            guard found.location != NSNotFound, found.length > 0 else { return out + [whole.substring(from: at)] }
            out.append(whole.substring(with: NSRange(location: at, length: found.location - at)))
            at = found.location + found.length
        }
    }

    /// Without white space at both ends.
    public var trimmed: String {
        let scalars = unicodeScalars
        guard let first = scalars.firstIndex(where: { !$0.isSpace }),
            let last = scalars.lastIndex(where: { !$0.isSpace })
        else { return "" }
        return String(scalars[first...last])
    }

    /// The lines, for every kind of line break.
    var allLines: [String] {
        var out: [String] = [], line = String.UnicodeScalarView(), afterReturn = false
        for scalar in unicodeScalars {
            switch scalar.value {
            case 0x0A where afterReturn:
                afterReturn = false
                continue
            case 0x0A, 0x0B, 0x0C, 0x0D, 0x1C, 0x1D, 0x1E, 0x85, 0x2028, 0x2029:
                out.append(String(line))
                line = String.UnicodeScalarView()
                afterReturn = scalar.value == 0x0D
            default:
                line.append(scalar)
                afterReturn = false
            }
        }
        if !line.isEmpty { out.append(String(line)) }
        return out
    }

    /// How many letters, signs and digits there are, without white space.
    public var letterCount: Int { unicodeScalars.count { !$0.isSpace } }

    /// The code points of a UTF-16 range, as text views count.
    func part(_ from: Int, _ to: Int) -> String {
        (self as NSString).substring(with: NSRange(location: from, length: to - from))
    }

    public var utf16Length: Int { utf16.count }

    /// Unicode's composed form, in which each syllable has one spelling.
    public var composed: String { precomposedStringWithCanonicalMapping }
}
