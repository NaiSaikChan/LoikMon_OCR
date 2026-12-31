/// A piece of a page in a file: a paragraph, or pictures that stand side by side.
public enum ExportPart: Sendable {
    case text(TextBlock)
    case pictures([ExportPicture])

    /// A short paragraph, which is probably the caption when it comes after a picture.
    public var isCaption: Bool {
        guard case .text(let block) = self, !block.isHeading, TextTable.rows(of: block.text) == nil else { return false }
        return block.text.unicodeScalars.count <= 200
    }

    /// The parts of a page. A picture that is not in `pictures` is left out.
    static func parts(of blocks: [TextBlock], pictures: [PageBox: ExportPicture]) -> [ExportPart] {
        var out: [ExportPart] = [], last: PageBox?
        for var block in blocks {
            if let mark = block.place.chapter, mark.isAbove {  // the title is not in the text
                let title = Placement(label: "Section-Header", chapter: ChapterMark(level: mark.level))
                (out, last) = (out + [.text(TextBlock(text: mark.title, place: title))], nil)
                block.place.chapter = nil
            }
            guard block.isPicture else {
                (out, last) = (out + [.text(block)], nil)
                continue
            }
            guard let box = block.place.boxes.first, let picture = pictures[box] else { continue }
            if let old = last, case .pictures(let row) = out.last, isBeside(old, box) {
                out[out.count - 1] = .pictures(row + [picture])
            } else {
                out.append(.pictures([picture]))
            }
            last = box
        }
        return out
    }

    /// Whether the second picture stands to the right of the first one, at the same height.
    private static func isBeside(_ a: PageBox, _ b: PageBox) -> Bool {
        b.x0 >= a.x1 - 10 && Double(min(a.y1, b.y1) - max(a.y0, b.y0)) > 0.5 * Double(min(a.height, b.height))
    }

    /// The sizes of pictures in one row, with a gap between them.
    public static func sizes(of row: [ExportPicture], sheet: Double, width: Double, height: Double, gap: Double) -> [(width: Double, height: Double)] {
        let room = width - gap * Double(row.count - 1), sizes = row.map { $0.size(sheet: sheet, width: room, height: height) }
        let scale = min(1, room / sizes.reduce(0) { $0 + $1.width })
        return sizes.map { ($0.width * scale, $0.height * scale) }
    }
}
