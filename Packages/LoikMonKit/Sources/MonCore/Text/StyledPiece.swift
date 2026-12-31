import Foundation

/// Letters that look the same. In a document `<b>text</b>`, `<i>text</i>` and `<b><i>text</i></b>` are bold and italic
/// text. The marks never contain each other in another way, a line break or a `|`; anything else is ordinary text.
public struct StyledPiece: Equatable, Sendable {
    public var bold: Bool
    public var italic: Bool
    public var text: String

    public init(bold: Bool = false, italic: Bool = false, text: String) {
        self.bold = bold
        self.italic = italic
        self.text = text
    }

    private static let marks = Pattern("<b><i>([^\\n|]+?)</i></b>|<b>([^\\n|]+?)</b>|<i>([^\\n|]+?)</i>")
    private static let part = Pattern("[^\\n|]+")
    private static let ends = Pattern("^(\\s*)(.*?)(\\s*)$")

    public static func pieces(of text: String) -> [StyledPiece] {
        var out: [StyledPiece] = [], at = 0
        for match in marks.matches(in: text) {
            out.append(StyledPiece(text: text.part(at, match.range.location)))
            let both = match.groups[1], bold = match.groups[2], italic = match.groups[3]
            out.append(StyledPiece(bold: both != nil || bold != nil, italic: both != nil || italic != nil, text: both ?? bold ?? italic ?? ""))
            at = match.range.location + match.range.length
        }
        out.append(StyledPiece(text: text.part(at, text.utf16Length)))
        return out.filter { !$0.text.isEmpty }
    }

    /// The text without the marks for bold and italic.
    public static func plain(_ text: String) -> String { pieces(of: text).map(\.text).joined() }

    /// The same on one line, for a table of contents.
    public static func oneLine(_ text: String) -> String {
        plain(text).split(whereSeparator: \.isWhitespace).joined(separator: " ")
    }

    /// The opposite of `pieces(of:)`. Spaces at the ends of a bold or italic piece stay outside.
    public static func markup(_ pieces: [StyledPiece]) -> String {
        joined(pieces).map { piece in
            guard piece.bold || piece.italic else { return piece.text }
            let open = (piece.bold ? "<b>" : "") + (piece.italic ? "<i>" : "")
            let close = (piece.italic ? "</i>" : "") + (piece.bold ? "</b>" : "")
            return part.replacing(in: piece.text) { match in
                let whole = match.groups[0] ?? ""
                guard let g = ends.matches(in: whole).first?.groups, let inner = g[2], !inner.isEmpty else { return whole }
                return "\(g[1] ?? "")\(open)\(inner)\(close)\(g[3] ?? "")"
            }
        }.joined()
    }

    /// Neighbours that look the same become one piece.
    static func joined(_ pieces: [StyledPiece]) -> [StyledPiece] {
        pieces.reduce(into: []) { out, piece in
            if let last = out.last, last.bold == piece.bold, last.italic == piece.italic {
                out[out.count - 1].text += piece.text
            } else {
                out.append(piece)
            }
        }
    }

    /// The pieces between two places, which are counted in UTF-16 units without the marks.
    private static func slice(_ text: String, from: Int, to: Int = .max) -> [StyledPiece] {
        var out: [StyledPiece] = [], at = 0
        for piece in pieces(of: text) {
            let length = piece.text.utf16Length
            let a = min(length, max(0, from - at)), b = to == .max ? length : min(length, max(0, to - at))
            if a < b { out.append(StyledPiece(bold: piece.bold, italic: piece.italic, text: piece.text.part(a, b))) }
            at += length
        }
        return out
    }

    /// The part of a marked text between two places, which are counted in UTF-16 units without the marks.
    public static func cut(_ text: String, from: Int, to: Int = .max) -> String { markup(slice(text, from: from, to: to)) }

    /// Replaces text also where a part of it is bold or italic. The new text looks like the first letter of the old.
    public static func replacing(_ what: String, with by: String, in text: String) -> String {
        let whole = plain(text) as NSString
        var out: [StyledPiece] = [], at = 0
        while true {
            let found = whole.range(of: what, options: .literal, range: NSRange(location: at, length: whole.length - at))
            guard found.location != NSNotFound, found.length > 0 else { break }
            out += slice(text, from: at, to: found.location)
            let old = slice(text, from: found.location, to: found.location + 1).first
            out.append(StyledPiece(bold: old?.bold ?? false, italic: old?.italic ?? false, text: by))
            at = found.location + found.length
        }
        return at == 0 ? text : markup(out + slice(text, from: at))
    }
}
