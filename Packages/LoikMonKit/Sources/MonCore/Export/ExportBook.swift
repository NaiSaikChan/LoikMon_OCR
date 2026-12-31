import Foundation

/// A document as it goes into a file.
public struct ExportBook: Sendable {
    public struct Page: Sendable {
        /// Such as "12".
        public let name: String
        public let parts: [ExportPart]

        public init(name: String, blocks: [TextBlock], pictures: [PageBox: ExportPicture] = [:]) {
            (self.name, parts) = (name, ExportPart.parts(of: blocks, pictures: pictures))
        }
    }

    public var title: String
    public var author = ""
    public var language = BookDetails.Language.mon
    public var year = ""
    public var font = ExportFont(.pyidaungsu)
    /// Only the pages that have text or pictures.
    public let pages: [Page]
    /// Whether the user, or the printed table of contents, says where the chapters begin.
    public let hasChapters: Bool
    /// Whether each scanned page starts a new page.
    public var startsPages = false
    /// A JPEG picture and its size in pixels.
    public var cover: (jpeg: Data, width: Int, height: Int)?

    public init(title: String, pages: [Page]) {
        (self.title, self.pages) = (title, pages.filter { !$0.parts.isEmpty })
        hasChapters = pages.contains { page in
            page.parts.contains { if case .text(let block) = $0 { block.place.chapter != nil } else { false } }
        }
    }

    /// The line of this paragraph in the table of contents of the file. Without chapters, every heading has one.
    public func contentsEntry(of block: TextBlock) -> (title: String, level: Int)? {
        guard hasChapters else { return block.isHeading ? (Self.oneLine(block.text), 1) : nil }
        return block.place.chapter.map { (block.chapterTitle ?? "", $0.level) }
    }

    /// Width and height of the cover when it is as large as this space allows.
    static func fitted(_ cover: (jpeg: Data, width: Int, height: Int), width: Double, height: Double) -> (width: Double, height: Double) {
        let scale = min(width / Double(cover.width), height / Double(cover.height))
        return (Double(cover.width) * scale, Double(cover.height) * scale)
    }

    /// Without control characters, which are not allowed in XML.
    public static func clean(_ text: String) -> String {
        String(scalars: text.unicodeScalars.filter { $0 == "\n" || $0.properties.generalCategory != .control })
    }

    static func escaped(_ text: String) -> String {
        clean(text).replacing("&", with: "&amp;").replacing("<", with: "&lt;").replacing(">", with: "&gt;").replacing("\"", with: "&quot;")
    }

    /// The title of a heading on one line, for a table of contents.
    public static func oneLine(_ text: String) -> String {
        StyledPiece.oneLine(text)
    }

    static var time: String { Date.now.formatted(.iso8601) }
}
