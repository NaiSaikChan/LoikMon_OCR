import Foundation

/// An EPUB book.
public enum EPUBExport {
    /// A heading starts a new file when the one before has at least this many characters.
    private static let chapter = 3000, longest = 60_000

    private struct Part { let page: String, content: ExportPart }

    /// The files of the book. Each one starts on a new page of the reader.
    private static func files(_ book: ExportBook) -> [[Part]] {
        var out: [[Part]] = [], size = 0
        for page in book.pages {
            for (i, part) in page.parts.enumerated() {
                let block: TextBlock? = if case .text(let block) = part { block } else { nil }
                let startsFile = book.startsPages ? i == 0
                    : book.hasChapters ? block?.place.chapter != nil || size > longest : block?.isHeading == true && size >= chapter || size > longest
                if out.isEmpty || startsFile { (out, size) = (out + [[]], 0) }
                out[out.count - 1].append(Part(page: page.name, content: part))
                size += block?.text.unicodeScalars.count ?? 0
            }
        }
        return out
    }

    private static func look(_ text: String) -> String {
        StyledPiece.pieces(of: text).map { piece in
            var out = ExportBook.escaped(piece.text).replacing("\n", with: "<br/>")
            if piece.italic { out = "<i>\(out)</i>" }
            if piece.bold { out = "<b>\(out)</b>" }
            return out
        }.joined()
    }

    public static func data(_ book: ExportBook) throws -> Data {
        let language = book.language.rawValue, title = book.title.isEmpty ? "LoikMon OCR" : ExportBook.escaped(book.title)
        func page(_ body: String, _ more: String = "") -> String {
            "<?xml version=\"1.0\" encoding=\"UTF-8\"?>\n<!DOCTYPE html>\n<html xmlns=\"http://www.w3.org/1999/xhtml\"\(more) xml:lang=\"\(language)\" "
                + "lang=\"\(language)\"><head><meta charset=\"UTF-8\"/><title>\(title)</title><link rel=\"stylesheet\" type=\"text/css\" href=\"style.css\"/>"
                + "</head><body>\(body)</body></html>"
        }

        var texts: [(file: String, data: String)] = [], contents: [(target: String, name: String, level: Int)] = [], pages: [(target: String, name: String)] = []
        var headings = 0, pictures: [Data] = []
        for (n, parts) in files(book).enumerated() {
            let number = String(n + 1), file = "text\(String(repeating: "0", count: max(0, 4 - number.count)))\(number).xhtml"
            let body = parts.map { part -> String in
                let block: TextBlock
                switch part.content {
                case .text(let text): block = text
                case .pictures(let row):
                    // As wide as on the page, whose text takes about 78% of the paper.
                    let sizes = ExportPart.sizes(of: row, sheet: 100 / 0.78, width: 100, height: 130, gap: 2)
                    return "<div class=\"picture\">" + zip(row, sizes).map { picture, size in
                        pictures.append(picture.jpeg)
                        return "<img src=\"picture\(pictures.count).jpg\" alt=\"\" style=\"width: \(Int(size.width))%\"/>"
                    }.joined(separator: " ") + "</div>"
                }
                if let rows = TextTable.rows(of: block.text) {
                    return "<table>" + rows.map { "<tr>" + $0.map { "<td>\(look($0))</td>" }.joined() + "</tr>" }.joined() + "</table>"
                }
                guard block.isHeading else { return "<p>\(look(block.text))</p>" }
                // Headings that are not in the table of contents are one step smaller than the smallest chapter.
                guard let entry = book.contentsEntry(of: block) else { return "<h5>\(look(block.text))</h5>" }
                headings += 1
                contents.append(("\(file)#h\(headings)", ExportBook.escaped(entry.title), entry.level))
                return "<h\(entry.level + 1) id=\"h\(headings)\">\(look(block.text))</h\(entry.level + 1)>"
            }
            texts.append((file, page(body.joined(separator: "\n"))))
            pages.append((file, ExportBook.escaped(parts[0].page)))
        }
        if texts.isEmpty { (texts, pages) = ([("text0001.xhtml", page("<p></p>"))], [("text0001.xhtml", title)]) }
        if contents.isEmpty { contents = book.startsPages ? pages.map { ($0.target, $0.name, 1) } : [(pages[0].target, title, 1)] }  // no headings

        let tree = ContentsTree.trees(contents.map(\.level))
        func list(_ items: [ContentsTree]) -> String {
            "<ol>" + items.map { "<li><a href=\"\(contents[$0.index].target)\">\(contents[$0.index].name)</a>\($0.parts.isEmpty ? "" : list($0.parts))</li>" }.joined() + "</ol>"
        }
        func points(_ items: [ContentsTree]) -> String {
            items.map { item in
                "<navPoint id=\"n\(item.index + 1)\" playOrder=\"\(item.index + 1)\"><navLabel><text>\(contents[item.index].name)</text></navLabel>"
                    + "<content src=\"\(contents[item.index].target)\"/>\(points(item.parts))</navPoint>"
            }.joined()
        }

        let id = "urn:uuid:\(UUID().uuidString.lowercased())"
        let nav = page("<nav epub:type=\"toc\" id=\"toc\"><h1>\(title)</h1>" + list(tree) + "</nav>", " xmlns:epub=\"http://www.idpf.org/2007/ops\"")
        let ncx = "<?xml version=\"1.0\" encoding=\"UTF-8\"?>\n<ncx xmlns=\"http://www.daisy.org/z3986/2005/ncx/\" version=\"2005-1\"><head>"
            + "<meta name=\"dtb:uid\" content=\"\(id)\"/></head><docTitle><text>\(title)</text></docTitle><navMap>"
            + points(tree) + "</navMap></ncx>"

        var about = book.author.isEmpty ? "" : "<dc:creator>\(ExportBook.escaped(book.author))</dc:creator>"
        if !book.year.isEmpty { about += "<dc:date>\(String(repeating: "0", count: max(0, 4 - book.year.count)))\(book.year)</dc:date>" }
        var items = ""
        if book.cover != nil {
            texts.insert(("cover.xhtml", page("<div class=\"cover\"><img src=\"cover.jpg\" alt=\"\(title)\"/></div>")), at: 0)
            about += "<meta name=\"cover\" content=\"cover\"/>"  // older readers look here, newer ones at the properties below
            items = "<item id=\"cover\" href=\"cover.jpg\" media-type=\"image/jpeg\" properties=\"cover-image\"/>"
        }
        items += texts.enumerated().map { "<item id=\"t\($0)\" href=\"\($1.file)\" media-type=\"application/xhtml+xml\"/>" }.joined()
        items += pictures.indices.map { "<item id=\"p\($0 + 1)\" href=\"picture\($0 + 1).jpg\" media-type=\"image/jpeg\"/>" }.joined()
        let fonts = book.font.embeddedAsList.enumerated().map { (name: "font\($0 + 1).\($1.file.pathExtension.lowercased())", font: $1) }
        let fontItems = fonts.enumerated().map {
            "<item id=\"font\($0 + 1)\" href=\"\($1.name)\" media-type=\"font/\($1.font.file.pathExtension.lowercased())\"/>"
        }.joined()
        let quoted = { (family: String) in "\"\(family.replacing("\\", with: "").replacing("\"", with: ""))\"" }
        let families = ([book.font.family] + fonts.map(\.font.family).filter { $0 != book.font.family }).map(quoted).joined(separator: ", ")
        let opf = "<?xml version=\"1.0\" encoding=\"UTF-8\"?>\n<package xmlns=\"http://www.idpf.org/2007/opf\" version=\"3.0\" unique-identifier=\"id\" "
            + "xml:lang=\"\(language)\"><metadata xmlns:dc=\"http://purl.org/dc/elements/1.1/\"><dc:identifier id=\"id\">\(id)</dc:identifier>"
            + "<dc:title>\(title)</dc:title><dc:language>\(language)</dc:language>\(about)<meta property=\"dcterms:modified\">\(ExportBook.time)</meta></metadata>"
            + "<manifest><item id=\"nav\" href=\"nav.xhtml\" media-type=\"application/xhtml+xml\" properties=\"nav\"/>"
            + "<item id=\"ncx\" href=\"toc.ncx\" media-type=\"application/x-dtbncx+xml\"/><item id=\"css\" href=\"style.css\" media-type=\"text/css\"/>"
            + "\(fontItems)\(items)</manifest><spine toc=\"ncx\">"
            + texts.indices.map { "<itemref idref=\"t\($0)\"/>" }.joined() + "</spine></package>"
        // Readers do not know Mon and would end lines inside its syllables, so lines end at spaces (keep-all).
        let css = """
            \(fonts.map { "@font-face { font-family: \(quoted($0.font.family)); src: url(\($0.name)); }" }.joined(separator: "\n"))
            body { font-family: \(families), "Padauk", serif; line-height: 1.8; word-break: keep-all; overflow-wrap: break-word; }
            p { margin: 0 0 0.8em; }
            h1, h2 { font-size: 1.3em; font-weight: normal; line-height: 1.7; margin: 1.2em 0 0.6em; page-break-after: avoid; }
            h3 { font-size: 1.2em; font-weight: normal; line-height: 1.7; margin: 1.1em 0 0.5em; page-break-after: avoid; }
            h4, h5 { font-size: 1.1em; font-weight: normal; line-height: 1.7; margin: 1em 0 0.5em; page-break-after: avoid; }
            .cover { text-align: center; }
            .cover img { max-width: 100%; max-height: 98vh; }
            .picture { margin: 0.4em 0 1em; text-align: center; page-break-inside: avoid; page-break-after: avoid; }
            .picture img { height: auto; vertical-align: middle; }
            table { border-collapse: collapse; margin: 0 0 0.8em; }
            td { border: 1px solid #888; padding: 0.1em 0.4em; vertical-align: top; }

            """
        let container = "<?xml version=\"1.0\" encoding=\"UTF-8\"?>\n<container version=\"1.0\" xmlns=\"urn:oasis:names:tc:opendocument:xmlns:container\">"
            + "<rootfiles><rootfile full-path=\"OEBPS/content.opf\" media-type=\"application/oebps-package+xml\"/></rootfiles></container>"

        var zip = ZipArchive()
        zip.add("mimetype", "application/epub+zip")  // must be the first
        zip.add("META-INF/container.xml", container)
        zip.add("OEBPS/content.opf", opf)
        zip.add("OEBPS/nav.xhtml", nav)
        zip.add("OEBPS/toc.ncx", ncx)
        zip.add("OEBPS/style.css", css)
        for font in fonts { zip.add("OEBPS/\(font.name)", try Data(contentsOf: font.font.file)) }
        if let cover = book.cover { zip.add("OEBPS/cover.jpg", cover.jpeg) }
        for (i, picture) in pictures.enumerated() { zip.add("OEBPS/picture\(i + 1).jpg", picture) }
        for text in texts { zip.add("OEBPS/\(text.file)", text.data) }
        return zip.finished()
    }
}
