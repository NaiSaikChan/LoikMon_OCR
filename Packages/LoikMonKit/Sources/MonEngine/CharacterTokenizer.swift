import Foundation
import MonCore

/// Surya's tokenizer: one token for each character, and one for each HTML tag, common English word and other mark it knows.
struct CharacterTokenizer: Sendable {
    private typealias Marks = [Unicode.Scalar: [(text: [Unicode.Scalar], id: Int)]]
    private let ids: [String: Int]
    private let texts: [Int: String]
    /// Looked for in the whole text first.
    private let strong: Marks
    /// Looked for in what is left.
    private let weak: Marks
    private let unknown: Int

    private struct File: Decodable {
        struct Model: Decodable {
            let vocab: [Entry]
            let unk_token: String?
            /// Read as a list: in a dictionary, different spellings of one character would fall together.
            struct Entry { let text: String, id: Int }
            private struct Key: CodingKey {
                let stringValue: String
                var intValue: Int? { nil }
                init(stringValue: String) { self.stringValue = stringValue }
                init?(intValue: Int) { nil }
            }
            private enum Names: String, CodingKey { case vocab, unk_token }
            init(from decoder: any Decoder) throws {
                let values = try decoder.container(keyedBy: Names.self)
                unk_token = try values.decodeIfPresent(String.self, forKey: .unk_token)
                let list = try values.nestedContainer(keyedBy: Key.self, forKey: .vocab)
                vocab = try list.allKeys.map { Entry(text: $0.stringValue, id: try list.decode(Int.self, forKey: $0)) }
            }
        }
        struct Mark: Decodable { let id: Int, content: String, normalized: Bool }
        let model: Model
        let added_tokens: [Mark]
    }

    init(contentsOf url: URL) throws {
        let file = try JSONDecoder().decode(File.self, from: Data(contentsOf: url))
        var ids: [String: Int] = [:], texts: [Int: String] = [:]
        for entry in file.model.vocab { (ids[entry.text], texts[entry.id]) = (entry.id, entry.text) }
        for mark in file.added_tokens { texts[mark.id] = mark.content }
        (self.ids, self.texts) = (ids, texts)
        strong = Self.marks(file.added_tokens.filter { !$0.normalized })
        weak = Self.marks(file.added_tokens.filter(\.normalized))
        unknown = file.model.unk_token.flatMap { ids[$0] } ?? 0
    }

    private static func marks(_ list: [File.Mark]) -> Marks {
        var out: Marks = [:]
        for mark in list {
            let letters = Array(mark.content.unicodeScalars)
            if let first = letters.first { out[first, default: []].append((letters, mark.id)) }
        }
        return out.mapValues { $0.sorted { $0.text.count > $1.text.count } }
    }

    func encode(_ text: String) -> [Int] {
        split(Array(text.unicodeScalars)[...], by: strong) { gap in
            split(gap, by: weak) { $0.map { ids[String($0)] ?? unknown } }
        }
    }

    /// Finds the marks from left to right, the longest one at each place, and leaves the gaps to `rest`.
    private func split(_ letters: ArraySlice<Unicode.Scalar>, by marks: Marks, rest: (ArraySlice<Unicode.Scalar>) -> [Int]) -> [Int] {
        var out: [Int] = [], at = letters.startIndex, gap = at
        while at < letters.endIndex {
            if let mark = marks[letters[at]]?.first(where: { letters[at...].starts(with: $0.text) }) {
                out += rest(letters[gap..<at])
                out.append(mark.id)
                at += mark.text.count
                gap = at
            } else {
                at += 1
            }
        }
        return out + rest(letters[gap...])
    }

    func decode(_ tokens: [Int]) -> String { tokens.map { texts[$0] ?? "" }.joined() }
}
