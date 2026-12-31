import Foundation

/// Where a paragraph stands on the page.
public struct Placement: Codable, Equatable, Sendable {
    public var label: String
    public var boxes: [PageBox]
    /// Set when a chapter begins here.
    public var chapter: ChapterMark?

    public init(label: String = "Text", boxes: [PageBox] = [], chapter: ChapterMark? = nil) {
        (self.label, self.boxes, self.chapter) = (label, boxes, chapter)
    }
}

/// A paragraph with its place on the page, or a picture, which has a place but no text.
public struct TextBlock: Equatable, Sendable {
    public var text: String
    public var place: Placement

    public init(text: String = "", place: Placement = Placement()) {
        (self.text, self.place) = (text, place)
    }

    public init(picture box: PageBox) { self.init(place: Placement(label: Self.picture, boxes: [box])) }

    private static let picture = "Image"
    public var isPicture: Bool { place.label == Self.picture && !place.boxes.isEmpty }

    static let headings: Set<String> = ["Section-Header", "Title"]
    public var isHeading: Bool {
        get { Self.headings.contains(place.label) }
        set { place.label = newValue ? "Section-Header" : "Text" }
    }

    /// The title of the chapter that begins here, on one line.
    public var chapterTitle: String? {
        place.chapter.map { $0.title.isEmpty ? StyledPiece.oneLine(text) : $0.title }
    }

    /// Without the mark of a chapter: for the second part of a paragraph that was split.
    var withoutChapter: TextBlock {
        var block = self
        block.place.chapter = nil
        return block
    }
}
