import Foundation

/// What was found when the app looked for the table of contents that is printed in a book.
public struct ChapterSearch: Codable, Equatable, Sendable {
    /// The pages of the table. Empty: the book has none, or its titles are not in the text.
    public var contents: [PageKey] = []
    /// Titles in the table whose place in the book was not found.
    public var missing: [String] = []

    public init(contents: [PageKey] = [], missing: [String] = []) { (self.contents, self.missing) = (contents, missing) }
}
