import Foundation

/// What an exported book says about itself.
public struct BookDetails: Codable, Equatable, Sendable {
    public enum Language: String, Codable, CaseIterable, Identifiable, Sendable {
        case mon = "mnw", burmese = "my", english = "en"
        public var id: Self { self }
    }

    public enum Cover: String, Codable, CaseIterable, Identifiable, Sendable {
        case firstPage, ownPicture, none
        public var id: Self { self }
    }

    /// Empty as long as the title is the name of the document.
    public var title = ""
    public var author = ""
    public var language = Language.mon
    /// Up to four digits, or empty.
    public var year = ""
    public var cover = Cover.firstPage

    public init() {}

    /// The year with 0-9, or nil when it is not a year.
    public static func year(from text: String) -> String? {
        let digits = PageRange.plainDigits(text.trimmed)
        return digits.count <= 4 && digits.allSatisfy { $0.isASCII && $0.isNumber } ? digits : nil
    }
}
