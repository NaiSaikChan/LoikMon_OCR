import CoreGraphics
import CoreText
import Foundation
import ImageIO
import MonCore

/// A PDF that can be searched and copied. CoreText stacks the Mon letters, and the letters go into the file.
nonisolated struct PDFExport {
    private static let sheet = CGRect(x: 0, y: 0, width: 595.28, height: 841.89)  // A4 in points
    private static let margin = 62.0, textSize = 12.0, headingSize = 16.0, leading = 1.95, padding = 4.0
    private static let closing = Set("၊။,.!?:;)]}”’\"'"), opening = Set("([{“‘")
    private static var room: Double { sheet.width - 2 * margin }

    /// Letters with one style.
    private struct Run {
        var text: String
        var bold: Bool
        var italic: Bool
    }

    private struct Heading {
        let title: String
        let page: Int
        let y: Double
    }

    private let context: CGContext
    private let output: NSMutableData
    private var y = 0.0
    private var pageCount = 0
    private var isOpen = false
    private var headings: [Heading] = []
    private let hasCover: Bool
    private let fonts: [Double: CTFont]

    static func data(_ book: ExportBook) throws -> Data {
        guard var writer = PDFExport(book) else { throw CocoaError(.fileWriteUnknown) }
        writer.write(book)
        return writer.output as Data
    }

    private init?(_ book: ExportBook) {
        let output = NSMutableData()
        var box = Self.sheet
        var about: [CFString: Any] = [kCGPDFContextTitle: ExportBook.clean(book.title), kCGPDFContextCreator: "Loik Mon OCR"]
        if !book.author.isEmpty { about[kCGPDFContextAuthor] = ExportBook.clean(book.author) }
        guard let consumer = CGDataConsumer(data: output), let context = CGContext(consumer: consumer, mediaBox: &box, about as CFDictionary),
            let main = Self.font(ExportFonts.main), let spare = Self.font(ExportFonts.spare)
        else { return nil }
        (self.output, self.context, hasCover) = (output, context, book.cover != nil)
        // Padauk has the few letters that Pyidaungsu lacks.
        let next = CTFontDescriptorCreateWithAttributes([kCTFontCascadeListAttribute: [spare]] as CFDictionary)
        fonts = Dictionary(uniqueKeysWithValues: [Self.textSize, Self.headingSize, 9].map { ($0, CTFontCreateWithFontDescriptor(CTFontDescriptorCreateCopyWithAttributes(main, CTFontDescriptorCopyAttributes(next)), $0, nil)) })
    }

    private static func font(_ url: URL) -> CTFontDescriptor? {
        (CTFontManagerCreateFontDescriptorsFromURL(url as CFURL) as? [CTFontDescriptor])?.first
    }

    // MARK: Pages

    private mutating func write(_ book: ExportBook) {
        if let cover = book.cover { drawCover(cover) }
        for page in book.pages {
            if !isOpen || book.startsPages { newPage() }
            for block in page.blocks {
                if let rows = TextTable.rows(of: block.text) { table(rows) } else { paragraph(block) }
            }
        }
        endPage()
        writeOutline()
        context.closePDF()
    }

    private mutating func newPage() {
        endPage()
        context.beginPDFPage(nil)
        (isOpen, y) = (true, Self.sheet.height - Self.margin)
        pageCount += 1
    }

    private mutating func endPage() {
        guard isOpen else { return }
        let number = [Run(text: String(pageCount), bold: false, italic: false)]
        draw(number, x: (Self.sheet.width - width(number, 9)) / 2, y: 32, size: 9)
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

    /// The headings, to jump to them.
    private func writeOutline() {
        guard !headings.isEmpty else { return }
        let children = headings.map { heading -> [CFString: Any] in
            [
                kCGPDFOutlineTitle: heading.title, kCGPDFOutlineDestination: heading.page + (hasCover ? 1 : 0),
                kCGPDFOutlineDestinationRect: CGRect(x: 0, y: heading.y - 20, width: Self.sheet.width, height: 20).dictionaryRepresentation,
            ]
        }
        CGPDFContextSetOutline(context, [kCGPDFOutlineChildren: children] as CFDictionary)
    }

    // MARK: Text

    private func line(_ runs: [Run], _ size: Double) -> CTLine {
        let text = NSMutableAttributedString()
        for run in runs {
            text.append(NSAttributedString(string: run.text, attributes: [NSAttributedString.Key(kCTFontAttributeName as String): fonts[size]!]))
        }
        return CTLineCreateWithAttributedString(text)
    }

    private func width(_ runs: [Run], _ size: Double) -> Double { CTLineGetTypographicBounds(line(runs, size), nil, nil, nil) }
    private func width(_ text: String, _ size: Double) -> Double { width([Run(text: text, bold: false, italic: false)], size) }

    /// Draws one line. Copying and searching find the real letters, because the glyphs of stacked letters do not tell them.
    private func draw(_ runs: [Run], x: Double, y: Double, size: Double) {
        CGPDFContextBeginTag(context, .span, [CGPDFTagProperty.actualText: runs.map(\.text).joined()] as CFDictionary)
        var x = x
        for run in runs {
            let line = line([run], size)
            context.saveGState()
            context.textMatrix = CGAffineTransform(a: 1, b: 0, c: run.italic ? 0.2 : 0, d: 1, tx: 0, ty: 0)
            if run.bold {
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

    private mutating func paragraph(_ block: TextBlock) {
        let size = block.isHeading ? Self.headingSize : Self.textSize, step = size * Self.leading
        let lines = styledLines(block.text, size, room: Self.room), isTop = y > Self.sheet.height - Self.margin - 1
        if block.isHeading {
            if !isTop { y -= 8 }
            // A heading stays with the text after it.
            if y - step * Double(lines.count) - 2 * Self.textSize * Self.leading < Self.margin, !isTop { newPage() }
        }
        for (i, line) in lines.enumerated() {
            if y - step < Self.margin { newPage() }
            if block.isHeading, i == 0 { headings.append(Heading(title: ExportBook.oneLine(block.text), page: pageCount, y: y)) }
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
