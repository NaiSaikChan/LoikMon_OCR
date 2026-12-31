import CoreGraphics
import CoreText
import Foundation
import ImageIO
import MonCore

/// A PDF that can be searched and copied. CoreText stacks the Mon letters, and the letters go into the file.
nonisolated struct PDFExport {
    private static let sheet = CGRect(x: 0, y: 0, width: 595.28, height: 841.89)  // A4 in points
    private static let margin = 62.0, textSize = 12.0, headingSize = 16.0, numberSize = 9.0, leading = 1.95, padding = 4.0, gap = 8.0, smallest = 0.75
    private static let closing = Set("၊။,.!?:;)]}”’\"'"), opening = Set("([{“‘")
    private static var room: Double { sheet.width - 2 * margin }

    /// Letters with one style.
    private struct Run {
        var text: String
        var bold: Bool
        var italic: Bool
    }

    private struct Style: Hashable {
        let size: Double
        let bold: Bool
        let italic: Bool
    }

    private struct Heading {
        let title: String
        let page: Int
        let y: Double
        let level: Int
    }

    private let book: ExportBook
    private let context: CGContext
    private let output: NSMutableData
    private var y = 0.0
    private var pageCount = 0
    private var isOpen = false
    private var hasOnlyHeadings = false  // on this page, so far
    private var headings: [Heading] = []
    private let hasCover: Bool
    private var faces: [Style: MonFont.Face] = [:]

    static func data(_ book: ExportBook) throws -> Data {
        guard var writer = PDFExport(book) else { throw CocoaError(.fileWriteUnknown) }
        writer.write()
        return writer.output as Data
    }

    private init?(_ book: ExportBook) {
        let output = NSMutableData()
        var box = Self.sheet
        var about: [CFString: Any] = [kCGPDFContextTitle: ExportBook.clean(book.title), kCGPDFContextCreator: "Loik Mon OCR"]
        if !book.author.isEmpty { about[kCGPDFContextAuthor] = ExportBook.clean(book.author) }
        guard let consumer = CGDataConsumer(data: output), let context = CGContext(consumer: consumer, mediaBox: &box, about as CFDictionary) else { return nil }
        (self.output, self.context, self.book, hasCover) = (output, context, book, book.cover != nil)
        let font = MonFont(family: book.font.family)
        for size in [Self.textSize, Self.headingSize, Self.numberSize] {
            for bold in [false, true] {
                for italic in [false, true] { faces[Style(size: size, bold: bold, italic: italic)] = font.face(size: size, bold: bold, italic: italic) }
            }
        }
    }

    // MARK: Pages

    private mutating func write() {
        if let cover = book.cover { drawCover(cover) }
        for page in book.pages {
            if !isOpen || book.startsPages { newPage() }
            let parts = page.parts
            for (i, part) in parts.enumerated() {
                switch part {
                case .text(let block): if let rows = TextTable.rows(of: block.text) { table(rows) } else { paragraph(block, before: parts[(i + 1)...]) }
                case .pictures(let row): pictures(row, before: parts[(i + 1)...])
                }
            }
        }
        endPage()
        writeOutline()
        context.closePDF()
    }

    private mutating func newPage() {
        endPage()
        context.beginPDFPage(nil)
        (isOpen, y, hasOnlyHeadings) = (true, Self.sheet.height - Self.margin, true)
        pageCount += 1
    }

    private mutating func endPage() {
        guard isOpen else { return }
        let number = String(pageCount)
        draw([Run(text: number, bold: false, italic: false)], x: (Self.sheet.width - width(number, Self.numberSize)) / 2, y: 32, size: Self.numberSize)
        context.endPDFPage()
        isOpen = false
    }

    private func drawCover(_ cover: (jpeg: Data, width: Int, height: Int)) {
        guard let source = CGImageSourceCreateWithData(cover.jpeg as CFData, nil), let image = CGImageSourceCreateImageAtIndex(source, 0, nil) else { return }
        let scale = min(Self.sheet.width / Double(cover.width), Self.sheet.height / Double(cover.height))
        let size = CGSize(width: Double(cover.width) * scale, height: Double(cover.height) * scale)
        context.beginPDFPage(nil)
        context.draw(image, in: CGRect(origin: CGPoint(x: (Self.sheet.width - size.width) / 2, y: (Self.sheet.height - size.height) / 2), size: size))
        context.endPDFPage()
    }

    private func sizes(_ row: [ExportPicture]) -> [(width: Double, height: Double)] {
        ExportPart.sizes(of: row, sheet: Self.sheet.width, width: Self.room, height: Self.sheet.height - 2 * Self.margin - 10, gap: Self.gap)
    }

    /// Pictures side by side, as wide as on the printed page. The JPEG data goes into the file as it is.
    private mutating func pictures(_ row: [ExportPicture], before next: ArraySlice<ExportPart>) {
        let gap = Self.gap, caption = captionSpace(next)
        var sizes = self.sizes(row), high = sizes.map(\.height).max() ?? 0
        let fit = (y - Self.margin - caption - 1) / high
        if hasOnlyHeadings, fit < 1, fit >= Self.smallest {  // a little smaller, so that heading, picture and caption stay together
            sizes = sizes.map { ($0.width * fit, $0.height * fit) }
            high *= fit
        } else if y - (high + caption < Self.sheet.height - 2 * Self.margin ? high + caption : high) < Self.margin {
            newPage()
        }
        hasOnlyHeadings = false
        var x = (Self.sheet.width - sizes.reduce(-gap) { $0 + $1.width + gap }) / 2
        for (picture, size) in zip(row, sizes) {
            if let data = CGDataProvider(data: picture.jpeg as CFData),
                let image = CGImage(jpegDataProviderSource: data, decode: nil, shouldInterpolate: true, intent: .defaultIntent)
            {
                context.draw(image, in: CGRect(x: x, y: y - (high + size.height) / 2, width: size.width, height: size.height))
            }
            x += size.width + gap
        }
        y -= high + 14
    }

    /// The headings or chapters, to jump to them.
    private func writeOutline() {
        guard !headings.isEmpty else { return }
        CGPDFContextSetOutline(context, [kCGPDFOutlineChildren: outline(ContentsTree.trees(headings.map(\.level)))] as CFDictionary)
    }

    private func outline(_ items: [ContentsTree]) -> [[CFString: Any]] {
        items.map { item in
            let heading = headings[item.index]
            var entry: [CFString: Any] = [
                kCGPDFOutlineTitle: heading.title, kCGPDFOutlineDestination: heading.page + (hasCover ? 1 : 0),
                kCGPDFOutlineDestinationRect: CGRect(x: 0, y: heading.y - 20, width: Self.sheet.width, height: 20).dictionaryRepresentation,
            ]
            if !item.parts.isEmpty { entry[kCGPDFOutlineChildren] = outline(item.parts) }
            return entry
        }
    }

    // MARK: Text

    private func line(_ run: Run, _ size: Double) -> (line: CTLine, face: MonFont.Face) {
        let face = faces[Style(size: size, bold: run.bold, italic: run.italic)]!
        let text = NSAttributedString(string: run.text, attributes: [NSAttributedString.Key(kCTFontAttributeName as String): face.font])
        return (CTLineCreateWithAttributedString(text), face)
    }

    private func width(_ text: String, _ size: Double) -> Double {
        CTLineGetTypographicBounds(line(Run(text: text, bold: false, italic: false), size).line, nil, nil, nil)
    }

    /// Draws one line. The tag has its real letters, because the glyphs of stacked letters do not tell them. Preview does
    /// not look at the tag: copying from there can mix up the order of Mon letters.
    private func draw(_ runs: [Run], x: Double, y: Double, size: Double) {
        CGPDFContextBeginTag(context, .span, [CGPDFTagProperty.actualText.rawValue: runs.map(\.text).joined()] as CFDictionary)
        var x = x
        for run in runs {
            let (line, face) = line(run, size)
            context.saveGState()
            context.textMatrix = CGAffineTransform(a: 1, b: 0, c: face.isSlanted ? 0.2 : 0, d: 1, tx: 0, ty: 0)
            if face.isStroked {
                context.setTextDrawingMode(.fillStroke)
                context.setLineWidth(0.03 * size)
            }
            context.textPosition = CGPoint(x: x, y: y)
            CTLineDraw(line, context)
            context.restoreGState()
            x += CTLineGetTypographicBounds(line, nil, nil, nil)
        }
        CGPDFContextEndTag(context)
    }

    /// Breaks one line of text: at a space if there is one near the end, else between syllables.
    private func lines(_ text: String, _ size: Double, room: Double) -> [String] {
        var parts: [String] = []
        for part in Self.spacesAndWords(text) {
            for syllable in part.first == " " ? [part] : Syllables.split(part) {
                if let last = parts.last, last.first != " ", syllable.first != " ", Self.closing.contains(syllable.first!) || Self.opening.contains(last.last!) {
                    parts[parts.count - 1] += syllable
                } else if syllable.first != " ", width(syllable, size) > room {  // a very long English word
                    parts += syllable.map(String.init)
                } else {
                    parts.append(syllable)
                }
            }
        }
        var out: [String] = [], now: [(text: String, width: Double)] = [], used = 0.0
        for part in parts {
            let wide = width(part, size)
            if !now.isEmpty, part.first != " ", used + wide > room {
                var keep = now.count
                if let space = now.lastIndex(where: { $0.text.first == " " }), space > 0, now[..<space].reduce(0, { $0 + $1.width }) > room * 0.8 { keep = space }
                out.append(now[..<keep].map(\.text).joined().trimmingCharacters(in: .whitespaces))
                now = Array(now[keep...])
                if now.first?.text.first == " " { now.removeFirst() }
                used = now.reduce(0) { $0 + $1.width }
            }
            now.append((part, wide))
            used += wide
        }
        return out + [now.map(\.text).joined().trimmingCharacters(in: .whitespaces)]
    }

    private static func spacesAndWords(_ text: String) -> [String] {
        text.reduce(into: []) { parts, letter in
            if let last = parts.last?.last, (last == " ") == (letter == " ") { parts[parts.count - 1].append(letter) } else { parts.append(String(letter)) }
        }
    }

    /// The lines of a paragraph, as pieces that are bold or italic.
    private func styledLines(_ text: String, _ size: Double, room: Double) -> [[Run]] {
        let pieces = StyledPiece.pieces(of: ExportBook.clean(text))
        let whole = pieces.map(\.text).joined()
        // The style of each letter, counted in Unicode scalars: a syllable can be cut by a style.
        let styles = pieces.flatMap { piece in Array(repeating: (piece.bold, piece.italic), count: piece.text.unicodeScalars.count) }
        let scalars = Array(whole.unicodeScalars)
        var out: [[Run]] = [], at = 0
        for part in whole.split(separator: "\n", omittingEmptySubsequences: false) {
            for line in lines(String(part), size, room: room) {
                let letters = Array(line.unicodeScalars)
                while at < scalars.count, !letters.isEmpty, scalars[at] != letters[0] { at += 1 }  // spaces and breaks between the lines
                var runs: [Run] = []
                for letter in letters where at < scalars.count {
                    let (bold, italic) = styles[at]
                    if let last = runs.last, last.bold == bold, last.italic == italic {
                        runs[runs.count - 1].text.unicodeScalars.append(letter)
                    } else {
                        runs.append(Run(text: String(letter), bold: bold, italic: italic))
                    }
                    at += 1
                }
                out.append(runs)
            }
        }
        return out
    }

    /// A caption stays with the picture above it.
    private func captionSpace(_ parts: ArraySlice<ExportPart>) -> Double {
        guard let part = parts.first, part.isCaption, case .text(let block) = part else { return 0 }
        return 14 + Self.textSize * Self.leading * Double(styledLines(block.text, Self.textSize, room: Self.room).count)
    }

    /// The space that has to be left under a heading: two lines of text, or all of the pictures and headings that follow.
    private func space(for parts: ArraySlice<ExportPart>, scale: Double = 1) -> Double {
        switch parts.first {
        case .pictures(let row): (sizes(row).map(\.height).max() ?? 0) * scale + captionSpace(parts.dropFirst())
        case .text(let block) where block.isHeading:
            15 + Self.headingSize * Self.leading * Double(styledLines(block.text, Self.headingSize, room: Self.room).count) + space(for: parts.dropFirst(), scale: scale)
        default: 2 * Self.textSize * Self.leading
        }
    }

    private mutating func paragraph(_ block: TextBlock, before next: ArraySlice<ExportPart>) {
        let size = block.isHeading ? Self.headingSize : Self.textSize, step = size * Self.leading
        let lines = styledLines(block.text, size, room: Self.room), isTop = y > Self.sheet.height - Self.margin - 1
        if block.isHeading {
            if !isTop { y -= 8 }
            // A heading stays with what comes after it, unless both do not fit on one page.
            let own = step * Double(lines.count), all = own + 7 + space(for: next), least = own + 2 * Self.textSize * Self.leading
            let isTogether = own + 7 + space(for: next, scale: Self.smallest) < Self.sheet.height - 2 * Self.margin
            if y - (isTogether ? all : least) < Self.margin, !hasOnlyHeadings { newPage() }
        } else {
            hasOnlyHeadings = false
        }
        for (i, line) in lines.enumerated() {
            if y - step < Self.margin { newPage() }
            if i == 0, let entry = book.contentsEntry(of: block) { headings.append(Heading(title: entry.title, page: pageCount, y: y, level: entry.level)) }
            draw(line, x: Self.margin, y: y - size * 1.25, size: size)
            y -= step
        }
        y -= 7
    }

    // MARK: Tables

    /// Narrow columns get what they need, and the wide ones share the rest.
    private func columns(_ rows: [[String]]) -> [Double] {
        let need = rows[0].indices.map { i in (rows.map { width(StyledPiece.plain(ExportBook.clean($0[i])), Self.textSize) }.max() ?? 0) + 2 * Self.padding + 1 }
        var out = need.map { _ in 0.0 }, wide = Set(need.indices)
        while !wide.isEmpty {
            let share = (Self.room - out.reduce(0, +)) / Double(wide.count)
            let narrow = wide.filter { need[$0] <= share }
            for i in narrow.isEmpty ? wide : narrow { out[i] = min(need[i], share) }
            wide = narrow.isEmpty ? [] : wide.subtracting(narrow)
        }
        return out
    }

    /// A table with lines around the cells. A row stays on one page when it fits there.
    private mutating func table(_ rows: [[String]]) {
        hasOnlyHeadings = false
        let widths = columns(rows), step = Self.textSize * Self.leading
        let most = Int((Self.sheet.height - 2 * Self.margin - 2 * Self.padding) / step)
        for row in rows {
            let cells = zip(row, widths).map { styledLines($0, Self.textSize, room: $1 - 2 * Self.padding) }
            for start in stride(from: 0, to: cells.map(\.count).max() ?? 0, by: most) {
                let part = cells.map { Array($0.dropFirst(start).prefix(most)) }
                let high = step * Double(part.map(\.count).max() ?? 0) + 2 * Self.padding
                if y - high < Self.margin { newPage() }
                var x = Self.margin
                for (lines, width) in zip(part, widths) {
                    context.setLineWidth(0.5)
                    context.setStrokeColor(CGColor(gray: 0.5, alpha: 1))
                    context.stroke(CGRect(x: x, y: y - high, width: width, height: high))
                    context.setStrokeColor(CGColor(gray: 0, alpha: 1))
                    for (i, line) in lines.enumerated() {
                        draw(line, x: x + Self.padding, y: y - Self.padding - Double(i) * step - Self.textSize * 1.25, size: Self.textSize)
                    }
                    x += width
                }
                y -= high
            }
        }
        y -= 14
    }
}
