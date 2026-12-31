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
    /// The pictures, once the user has moved, added or removed one. Nil: those that the model saw.
    public var pictures: [PictureMark]?
    /// Boxes of blocks that the user removed: they are not offered again.
    public var hidden: [PageBox]?
    /// The blocks that the model saw. Nil until it was asked.
    public var layout: [LayoutBlock]?
    public var isChecked = false
    /// The user removed all blocks, so those that the model saw are not offered any more.
    public var isCleared = false
    public var again: Again?
    /// What went wrong, for a page that could not be read.
    public var problem: String?

    public init(status: Status) { self.status = status }

    public var isEdited: Bool { text != read || pictures != nil || isCleared }

    /// The paragraphs and pictures in the order of reading, each with its place on the page.
    public var blocks: [TextBlock] {
        let paragraphs = paragraphs
        var out: [TextBlock] = [], marks = (pictures ?? foundPictures(among: paragraphs))[...]
        for i in 0...paragraphs.count {
            while let mark = marks.first, mark.paragraphs <= i || i == paragraphs.count {
                out.append(TextBlock(picture: mark.box))
                marks.removeFirst()
            }
            if i < paragraphs.count { out.append(paragraphs[i]) }
        }
        return out
    }

    /// The model lists pictures among the blocks with text, so each one goes after the paragraphs of the blocks before it.
    private func foundPictures(among paragraphs: [TextBlock]) -> [PictureMark] {
        guard !isCleared, let layout else { return [] }
        return PageLayout.pictures(in: layout).map { picture in
            func paragraph(_ blocks: ArraySlice<LayoutBlock>, last: Bool) -> Int? {
                let boxes = Set(blocks.filter(\.hasText).map(\.box))
                let isThere = { (block: TextBlock) in block.place.boxes.contains(where: boxes.contains) }
                return last ? paragraphs.lastIndex(where: isThere) : paragraphs.firstIndex(where: isThere)
            }
            let before = paragraph(layout[..<picture.index], last: true).map { $0 + 1 }
            let after = paragraph(layout[(picture.index + 1)...], last: false)
            let isFirst = !layout[..<picture.index].contains(where: \.hasText)
            return PictureMark(box: picture.box, paragraphs: before ?? after ?? (isFirst ? 0 : paragraphs.count))
        }
        .sorted { $0.paragraphs < $1.paragraphs }  // keeps the order of equal ones
    }

    private static func marks(in blocks: [TextBlock]) -> [PictureMark] {
        var count = 0, out: [PictureMark] = []
        for block in blocks {
            if block.isPicture { out.append(PictureMark(box: block.place.boxes[0], paragraphs: count)) } else { count += 1 }
        }
        return out
    }

    private var paragraphs: [TextBlock] {
        let texts = ModelAnswer.paragraphs(of: text)
        if let places, places.count == texts.count, isCleared || places.contains(where: { !$0.boxes.isEmpty || $0.chapter != nil }) {
            return zip(texts, places).map { TextBlock(text: $0, place: $1) }
        }
        return Self.placed(texts, on: layout ?? [])
    }

    /// Finds the block that each paragraph is printed in.
    private static func placed(_ texts: [String], on layout: [LayoutBlock]) -> [TextBlock] {
        let found = layout.filter(\.hasText)
        let lengths = texts.map { StyledPiece.plain($0).unicodeScalars.count }
        let matches = PageLayout.match(lengths: lengths, counts: PageLayout.sizes(found, total: lengths.reduce(0, +)))
        return zip(texts, matches).map { text, match in
            let largest = match.map { found[$0] }.max { $0.count < $1.count }
            return TextBlock(text: text, place: Placement(label: largest?.label ?? "Text", boxes: match.map { found[$0].box }))
        }
    }

    /// Places for the paragraphs that have none, when the user drew a block before the model was asked for the layout.
    static func placingRest(of blocks: [TextBlock], on layout: [LayoutBlock]) -> [TextBlock] {
        let rest = blocks.indices.filter { !blocks[$0].isPicture && blocks[$0].place.boxes.isEmpty && !blocks[$0].text.isEmpty }
        var blocks = blocks
        for (i, block) in zip(rest, placed(rest.map { blocks[$0].text }, on: layout)) {
            let chapter = blocks[i].place.chapter
            blocks[i].place = block.place
            blocks[i].place.chapter = chapter
            if chapter?.isAbove == false { blocks[i].isHeading = true }
        }
        return blocks
    }

    /// Blocks that the model saw, but that no paragraph belongs to.
    public func blocksWithoutText(besides blocks: [TextBlock]) -> [LayoutBlock] {
        guard status == .read, !isCleared else { return [] }
        let used = blocks.filter { !$0.isPicture }.flatMap(\.place.boxes) + (hidden ?? [])
        return (layout ?? []).filter { block in block.hasText && !used.contains { block.box.share(in: $0) >= 0.5 } }
    }

    /// Puts the marks of a page that was read by an older version of the app in the right order.
    mutating func orderMarks() { (read, text) = (SpellingRules.ordered(read), SpellingRules.ordered(text)) }

    /// Takes over the user's text as typed. The spelling rules were applied when the page was read.
    public mutating func setBlocks(_ blocks: [TextBlock]) {
        let parts = blocks.flatMap { block in
            block.isPicture ? [block] : ModelAnswer.paragraphs(of: SpellingRules.ordered(block.text.composed)).enumerated().map {
                let part = TextBlock(text: $1, place: block.place)
                return $0 == 0 ? part : part.withoutChapter
            }
        }
        let texts = parts.filter { !$0.isPicture }
        text = texts.map(\.text).joined(separator: "\n\n")
        places = texts.map(\.place)
        // Unchanged pictures stay nil: those of a page without a layout are still to be found.
        pictures = nil
        let marks = Self.marks(in: parts)
        if marks != foundPictures(among: paragraphs) { pictures = marks }
    }

    /// Takes over what the model saw. Pictures that the user has already drawn stay.
    mutating func setLayout(_ blocks: [LayoutBlock]) {
        let own = isCleared ? nil : pictures
        if !isCleared, let now = places, now.contains(where: { !$0.boxes.isEmpty || $0.chapter != nil }) {
            places = Self.placingRest(of: paragraphs, on: blocks).map(\.place)
        }
        layout = blocks
        guard let own else { return }
        pictures = nil
        let found = foundPictures(among: paragraphs).filter { new in !own.contains { new.box.share(in: $0.box) > 0.5 || $0.box.share(in: new.box) > 0.5 } }
        pictures = (own + found).sorted { $0.paragraphs < $1.paragraphs }
    }
}
