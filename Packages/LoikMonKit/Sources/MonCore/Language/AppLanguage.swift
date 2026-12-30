import Foundation

/// The languages of the screen.
public enum AppLanguage: String, CaseIterable, Identifiable, Sendable {
    case mon = "mnw", burmese = "my", english = "en"
    public var id: Self { self }

    /// In the language itself, so that everybody finds their own.
    public var name: String {
        switch self {
        case .mon: "ဘာသာမန်"
        case .burmese: "မြန်မာ"
        case .english: "English"
        }
    }

    /// Where to look for a word: Mon readers understand Burmese better than English.
    var chain: [AppLanguage] {
        switch self {
        case .mon: [.mon, .burmese, .english]
        case .burmese: [.burmese, .english]
        case .english: [.english]
        }
    }

    /// The best language for a Mac that prefers these languages.
    public static func preferred(by codes: [String]) -> AppLanguage {
        codes.lazy.compactMap { code in allCases.first { code == $0.rawValue || code.hasPrefix($0.rawValue + "-") } }.first ?? .english
    }
}
