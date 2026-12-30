import Foundation

/// Where a paragraph stands on the page.
public struct Placement: Codable, Equatable, Sendable {
    public var label: String
    public var boxes: [PageBox]

    public init(label: String = "Text", boxes: [PageBox] = []) {
        (self.label, self.boxes) = (label, boxes)
    }
}

/// A paragraph with its place on the page.
public struct TextBlock: Equatable, Sendable {
    public var text: String
    public var place: Placement

    public init(text: String = "", place: Placement = Placement()) {
        (self.text, self.place) = (text, place)
    }

    static let headings: Set<String> = ["Section-Header", "Title"]
    public var isHeading: Bool {
        get { Self.headings.contains(place.label) }
        set { place.label = newValue ? "Section-Header" : "Text" }
    }
}
