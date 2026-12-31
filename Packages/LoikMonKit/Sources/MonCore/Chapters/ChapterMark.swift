import Foundation

/// Says that a chapter begins with a paragraph. It is kept with the paragraph, so it moves along when the page is edited.
public struct ChapterMark: Codable, Equatable, Sendable {
    public static let levels = 1...3

    /// The title in the table of contents. Empty: the text of the paragraph.
    public var title = ""
    /// 1 is a chapter, 2 a part of a chapter.
    public var level = 1
    /// The title is not printed there, such as when it is inside a picture. It then goes above the paragraph.
    public var isAbove = false

    public init(title: String = "", level: Int = 1, isAbove: Bool = false) {
        (self.title, self.level, self.isAbove) = (title, level, isAbove)
    }
}
