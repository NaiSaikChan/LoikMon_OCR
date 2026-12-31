import Foundation

/// A line of a printed table of contents.
struct ContentsEntry: Equatable, Sendable {
    var title: String
    /// The printed page number, see `PrintedPage`.
    var page: Int?
    /// Lines without a page number right above. They are the start of this title, or titles of their own.
    var above: [String] = []
}
