import Foundation

/// The text of one page: as the model read it, and with the user's corrections.
public struct Page: Codable, Equatable, Sendable {
    public enum Status: String, Codable, Sendable {
        case read
        /// Read only where the user drew blocks.
        case drawn
        case blank
        case failed
    }

    /// Why the user should look at a page.
    public enum Warning: String, Codable, Sendable { case repeats, tooLong, missing }

    /// How the page was read.
    public struct Record: Codable, Equatable, Sendable {
        public var model = ""
        public var body = PageBody.whole
        public var turn = 0
        /// Characters that were read, and characters that the PDF itself holds there.
        public var read = 0
        public var inside = 0
        /// Read a second time, in two parts.
        public var inHalves = false

        public init() {}
    }

    /// The page is to be read once more.
    public struct Again: Codable, Equatable, Sendable {
        public var cutsMargins: Bool
        public init(cutsMargins: Bool) { self.cutsMargins = cutsMargins }
    }

    public var status: Status
    public var warning: Warning?
    public var record = Record()
    public var read = ""
    public var text = ""
    /// The place of each paragraph, once the user has changed something.
    public var places: [Placement]?
    /// The blocks that the model saw. Nil until it was asked.
    public var layout: [LayoutBlock]?
    public var isChecked = false
    /// The user removed all blocks, so those that the model saw are not offered any more.
    public var isCleared = false
    public var again: Again?
    /// What went wrong, for a page that could not be read.
    public var problem: String?

    public init(status: Status) { self.status = status }

    public var isEdited: Bool { text != read }

    /// The paragraphs, each with its place in the picture.
    public var blocks: [TextBlock] {
        let texts = ModelAnswer.paragraphs(of: text)
        if let places, places.count == texts.count, isCleared || places.contains(where: { !$0.boxes.isEmpty }) {
            return zip(texts, places).map { TextBlock(text: $0, place: $1) }
        }
        let found = (layout ?? []).filter(\.hasText)
        let lengths = texts.map { StyledPiece.plain($0).unicodeScalars.count }
        let matches = PageLayout.match(lengths: lengths, counts: PageLayout.sizes(found, total: lengths.reduce(0, +)))
        return zip(texts, matches).map { text, match in
            let largest = match.map { found[$0] }.max { $0.count < $1.count }
            return TextBlock(text: text, place: Placement(label: largest?.label ?? "Text", boxes: match.map { found[$0].box }))
        }
    }

    /// Blocks that the model saw, but that no paragraph belongs to.
    public func blocksWithoutText(besides blocks: [TextBlock]) -> [LayoutBlock] {
        guard status == .read, !isCleared else { return [] }
        let used = blocks.flatMap(\.place.boxes)
        return (layout ?? []).filter { block in block.hasText && !used.contains { block.box.share(in: $0) >= 0.5 } }
    }

    /// Takes over the user's text as typed. The spelling rules were applied when the page was read.
    public mutating func setBlocks(_ blocks: [TextBlock]) {
        let parts = blocks.flatMap { block in ModelAnswer.paragraphs(of: block.text.composed).map { ($0, block.place) } }
        text = parts.map(\.0).joined(separator: "\n\n")
        places = parts.map(\.1)
    }
}
