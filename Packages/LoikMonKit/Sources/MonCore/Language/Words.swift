import Foundation

/// The words of the screen in one language: `words[.start]`, `words[.pages, 12]`.
public struct Words: Equatable, Sendable {
    public let language: AppLanguage

    public init(_ language: AppLanguage) { self.language = language }

    static let table: [String: [String: String]] = {
        guard let url = Bundle.module.url(forResource: "words", withExtension: "json"), let data = try? Data(contentsOf: url) else { return [:] }
        let table = (try? JSONDecoder().decode([String: [String: String]].self, from: data)) ?? [:]
        return table.mapValues { $0.mapValues(Syllables.keptTogether) }
    }()

    private func text(_ key: String) -> String? {
        guard let texts = Self.table[key] else { return nil }
        return language.chain.lazy.compactMap { texts[$0.rawValue] }.first
    }

    public subscript(word: Word) -> String { text(word.rawValue) ?? word.rawValue }

    /// Numbers are written in the digits of the language.
    public subscript(word: Word, numbers: Int...) -> String {
        if language == .english, numbers.first == 1, let one = text(word.rawValue + ".one") { return filled(one, numbers.map(digits)) }
        return filled(self[word], numbers.map(digits))
    }

    public subscript(word: Word, texts: String...) -> String { filled(self[word], texts) }

    private func filled(_ text: String, _ parts: [String]) -> String {
        parts.enumerated().reduce(text) { $0.replacing("{\($1.offset)}", with: $1.element) }
    }

    /// Mon and Burmese share their digits.
    public func digits(_ number: Int) -> String {
        let plain = String(number)
        guard language != .english else { return plain }
        return String(scalars: plain.unicodeScalars.map { (48...57).contains($0.value) ? Unicode.Scalar(0x1040 + $0.value - 48)! : $0 })
    }

    /// "3 minutes".
    public func duration(_ seconds: Double) -> String {
        let minutes = Int((seconds / 60).rounded())
        if minutes < 1 { return self[.underOneMinute] }
        return minutes < 60 ? self[.minutes, minutes] : self[.hours, minutes / 60, minutes % 60]
    }

    public func date(_ date: Date) -> String {
        // Dates in Mon are not known to the system: they are written like Burmese ones.
        date.formatted(Date.FormatStyle(date: .abbreviated, time: .omitted).locale(Locale(identifier: language == .english ? "en_GB" : "my_MM")))
    }
}
