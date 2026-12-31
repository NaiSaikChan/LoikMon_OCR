import Foundation

/// What the library writes down about a document, besides its pages.
public struct DocumentInfo: Codable, Equatable, Sendable {
    public enum State: String, Codable, Sendable {
        /// The pages are being chosen.
        case new
        case queued, paused, done, failed
    }

    /// Why reading stopped.
    public enum Problem: String, Codable, Sendable {
        case memory, noModel, unknownModel, damagedModel, other
    }

    public let id: String
    public var title = ""
    public var created = Date.now
    public var updated = Date.now
    public var state = State.new
    public var problem: Problem?
    public var problemDetails = ""
    /// Whether running headers, footers and page numbers are left out.
    public var cutsMargins = true
    public var files: [SourceFile] = []
    public var book = BookDetails()
    /// Nil until the app has looked for the table of contents of the book.
    public var chapterSearch: ChapterSearch?
}
