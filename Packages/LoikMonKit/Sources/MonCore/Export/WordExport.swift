import Foundation

/// A Word document.
public enum WordExport {
    private static let head = "<?xml version=\"1.0\" encoding=\"UTF-8\" standalone=\"yes\"?>\n"
    private static let office = "http://schemas.openxmlformats.org/officeDocument/2006"
    private static let package = "http://schemas.openxmlformats.org/package/2006"
    private static let drawing = "http://schemas.openxmlformats.org/drawingml/2006"
    private static let word = "xmlns:w=\"http://schemas.openxmlformats.org/wordprocessingml/2006/main\" xmlns:r=\"\(office)/relationships\""
    private static let sheet = (width: 595.28, height: 841.89)  // A4 in points
    private static let textWidth = 9298  // between the margins, in twentieths of a point

    /// Word wants the first 32 bytes of an embedded font mixed with its key (ECMA-376, 17.8.1).
    static func hidden(font: Data, key: UUID) -> Data {
        let bytes = withUnsafeBytes(of: key.uuid) { Array($0.reversed()) }
        return Data(font.enumerated().prefix(32).map { $1 ^ bytes[$0 % 16] }) + font.dropFirst(32)
    }

    /// The text with its line breaks, bold and italic. Mon letters look at the settings that end in Cs.
    private static func runs(_ text: String) -> String {
        StyledPiece.pieces(of: text).map { piece in
            let look = (piece.bold ? "<w:b/><w:bCs/>" : "") + (piece.italic ? "<w:i/><w:iCs/>" : "")
            let lines = piece.text.components(separatedBy: "\n").map { $0.isEmpty ? "" : "<w:t xml:space=\"preserve\">\(ExportBook.escaped($0))</w:t>" }
            return "<w:r>\(look.isEmpty ? "" : "<w:rPr>\(look)</w:rPr>")\(lines.joined(separator: "<w:br/>"))</w:r>"
        }.joined()
    }

    /// A table with lines. The empty paragraph after it keeps two tables apart.
    private static func table(_ rows: [[String]]) -> String {
        let columns = rows[0].count, width = textWidth / columns
        let lines = ["top", "left", "bottom", "right", "insideH", "insideV"]
            .map { "<w:\($0) w:val=\"single\" w:sz=\"4\" w:space=\"0\" w:color=\"808080\"/>" }.joined()
        let cells = rows.map { row in
            "<w:tr><w:trPr><w:cantSplit/></w:trPr>" + row.map {
                "<w:tc><w:tcPr><w:tcW w:w=\"\(width)\" w:type=\"dxa\"/></w:tcPr><w:p><w:pPr><w:spacing w:after=\"0\"/></w:pPr>\(runs($0))</w:p></w:tc>"
            }.joined() + "</w:tr>"
        }.joined()
        return "<w:tbl><w:tblPr><w:tblW w:w=\"\(width * columns)\" w:type=\"dxa\"/><w:tblBorders>\(lines)</w:tblBorders></w:tblPr><w:tblGrid>"
            + String(repeating: "<w:gridCol w:w=\"\(width)\"/>", count: columns) + "</w:tblGrid>\(cells)</w:tbl><w:p/>"
    }

    /// The part of a drawing that is the same for the cover and for pictures in the text. The first link of a picture is rId5.
    private static func graphic(_ number: Int, _ extent: String) -> String {
        "<a:graphic xmlns:a=\"\(drawing)/main\"><a:graphicData uri=\"\(drawing)/picture\"><pic:pic xmlns:pic=\"\(drawing)/picture\">"
            + "<pic:nvPicPr><pic:cNvPr id=\"\(number)\" name=\"picture\(number).jpg\"/><pic:cNvPicPr/></pic:nvPicPr><pic:blipFill><a:blip r:embed=\"rId\(number + 4)\"/>"
            + "<a:stretch><a:fillRect/></a:stretch></pic:blipFill><pic:spPr><a:xfrm><a:off x=\"0\" y=\"0\"/><a:ext \(extent)/></a:xfrm>"
            + "<a:prstGeom prst=\"rect\"><a:avLst/></a:prstGeom></pic:spPr></pic:pic></a:graphicData></a:graphic>"
    }

    private static func extent(_ size: (width: Double, height: Double)) -> String {  // Word counts 12700 to a point
        "cx=\"\(Int(size.width * 12700))\" cy=\"\(Int(size.height * 12700))\""
    }

    /// The cover on a page of its own, in the middle of the sheet and as large as it allows.
    private static func cover(_ book: ExportBook, _ picture: (jpeg: Data, width: Int, height: Int)) -> String {
        let extent = extent(ExportBook.fitted(picture, width: sheet.width, height: sheet.height))
        let place = ["H", "V"].map { "<wp:position\($0) relativeFrom=\"page\"><wp:align>center</wp:align></wp:position\($0)>" }.joined()
        return "<w:p><w:r><w:drawing><wp:anchor xmlns:wp=\"\(drawing)/wordprocessingDrawing\" distT=\"0\" distB=\"0\" distL=\"0\" distR=\"0\" "
            + "simplePos=\"0\" relativeHeight=\"1\" behindDoc=\"0\" locked=\"0\" layoutInCell=\"1\" allowOverlap=\"1\"><wp:simplePos x=\"0\" y=\"0\"/>"
            + "\(place)<wp:extent \(extent)/><wp:wrapNone/><wp:docPr id=\"1\" name=\"Cover\" descr=\"\(ExportBook.escaped(book.title))\"/><wp:cNvGraphicFramePr/>"
            + "\(graphic(1, extent))</wp:anchor></w:drawing></w:r></w:p>"
    }

    /// Pictures in the text, as wide as on the printed page. `first`: the number of the first one in the document.
    private static func pictures(_ row: [ExportPicture], first: Int, start: String) -> String {
        let room = Double(textWidth) / 20, sizes = ExportPart.sizes(of: row, sheet: sheet.width, width: room, height: sheet.height - 180, gap: 8)
        let drawings = sizes.enumerated().map { i, size in
            let number = first + i, extent = extent(size)
            return "<w:r><w:drawing><wp:inline xmlns:wp=\"\(drawing)/wordprocessingDrawing\" distT=\"0\" distB=\"0\" distL=\"0\" distR=\"0\">"
                + "<wp:extent \(extent)/><wp:docPr id=\"\(number)\" name=\"Picture \(number)\"/><wp:cNvGraphicFramePr/>\(graphic(number, extent))</wp:inline></w:drawing></w:r>"
        }
        return "<w:p><w:pPr>\(start)<w:jc w:val=\"center\"/></w:pPr>" + drawings.joined(separator: "<w:r><w:t xml:space=\"preserve\"> </w:t></w:r>") + "</w:p>"
    }

    /// Word makes its own table of contents from the headings with a number.
    private static func style(of block: TextBlock, in book: ExportBook) -> String {
        guard block.isHeading else { return "" }
        return "<w:pStyle w:val=\"\(book.contentsEntry(of: block).map { "Heading\($0.level)" } ?? "Subheading")\"/>"
    }

    private static func headingStyle(_ id: String, _ name: String, size: Int, level: Int?) -> String {
        "<w:style w:type=\"paragraph\" w:styleId=\"\(id)\"><w:name w:val=\"\(name)\"/><w:basedOn w:val=\"Normal\"/>"
            + "<w:next w:val=\"Normal\"/><w:qFormat/><w:pPr><w:keepNext/><w:spacing w:before=\"280\" w:after=\"140\" w:line=\"\(size * 19 + 12)\" w:lineRule=\"atLeast\"/>"
            + "\(level.map { "<w:outlineLvl w:val=\"\($0 - 1)\"/>" } ?? "")</w:pPr><w:rPr><w:sz w:val=\"\(size)\"/><w:szCs w:val=\"\(size)\"/></w:rPr></w:style>"
    }

    /// The text of the document, and its pictures in the order of their numbers.
    private static func body(_ book: ExportBook) -> (text: String, pictures: [Data]) {
        var out = book.cover.map { cover(book, $0) } ?? "", files = book.cover.map { [$0.jpeg] } ?? []
        for (n, page) in book.pages.enumerated() {
            for (i, part) in page.parts.enumerated() {
                let startsPage = i == 0 && (n == 0 ? book.cover != nil : book.startsPages)
                let new = startsPage ? "<w:pageBreakBefore/>" : ""
                switch part {
                case .pictures(let row):
                    out += pictures(row, first: files.count + 1, start: (page.parts.dropFirst(i + 1).first?.isCaption == true ? "<w:keepNext/>" : "") + new)
                    files += row.map(\.jpeg)
                case .text(let block):
                    if let rows = TextTable.rows(of: block.text) {
                        out += (startsPage ? "<w:p><w:pPr>\(new)</w:pPr></w:p>" : "") + table(rows)
                    } else {
                        out += "<w:p><w:pPr>\(style(of: block, in: book))\(new)</w:pPr>\(runs(block.text))</w:p>"
                    }
                }
            }
        }
        return (out, files)
    }

    private static func relations(_ items: [(type: String, target: String)]) -> String {
        "\(head)<Relationships xmlns=\"\(package)/relationships\">"
            + items.enumerated().map { "<Relationship Id=\"rId\($0 + 1)\" Type=\"\($1.type)\" Target=\"\($1.target)\"/>" }.joined() + "</Relationships>"
    }

    public static func data(_ book: ExportBook) throws -> Data {
        let escaped = ExportBook.escaped, name = escaped(book.font.family), monName = escaped(book.font.monFamily)
        let (body, pictures) = body(book)
        let embedded = book.font.embeddedForScripts.map { (font: $0, key: UUID()) }
        let fonts = " w:ascii=\"\(name)\" w:hAnsi=\"\(name)\" w:eastAsia=\"\(monName)\" w:cs=\"\(monName)\""
        let document = "\(head)<w:document \(word)><w:body>\(body)<w:sectPr><w:footerReference w:type=\"default\" r:id=\"rId4\"/>"
            + "<w:pgSz w:w=\"11906\" w:h=\"16838\"/><w:pgMar w:top=\"1304\" w:right=\"1304\" w:bottom=\"1304\" w:left=\"1304\" "
            + "w:header=\"708\" w:footer=\"708\" w:gutter=\"0\"/>\(book.cover == nil ? "" : "<w:pgNumType w:start=\"0\"/><w:titlePg/>")"
            + "</w:sectPr></w:body></w:document>"
        let styles = "\(head)<w:styles \(word)><w:docDefaults><w:rPrDefault><w:rPr><w:rFonts\(fonts)/><w:sz w:val=\"24\"/><w:szCs w:val=\"24\"/>"
            + "<w:lang w:val=\"en-US\" w:bidi=\"my-MM\"/></w:rPr></w:rPrDefault><w:pPrDefault><w:pPr><w:spacing w:after=\"160\" "
            + "w:line=\"460\" w:lineRule=\"atLeast\"/></w:pPr></w:pPrDefault></w:docDefaults>"
            + "<w:style w:type=\"paragraph\" w:default=\"1\" w:styleId=\"Normal\"><w:name w:val=\"Normal\"/><w:qFormat/></w:style>"
            + ChapterMark.levels.map { headingStyle("Heading\($0)", "heading \($0)", size: 34 - 2 * $0, level: $0) }.joined()
            + headingStyle("Subheading", "Subheading", size: 26, level: nil) + "</w:styles>"
        let footer = "\(head)<w:ftr \(word)><w:p><w:pPr><w:jc w:val=\"center\"/></w:pPr><w:r><w:fldChar w:fldCharType=\"begin\"/></w:r><w:r>"
            + "<w:instrText xml:space=\"preserve\"> PAGE </w:instrText></w:r><w:r><w:fldChar w:fldCharType=\"separate\"/></w:r>"
            + "<w:r><w:t>1</w:t></w:r><w:r><w:fldChar w:fldCharType=\"end\"/></w:r></w:p></w:ftr>"
        let fontTable = "\(head)<w:fonts \(word)>" + embedded.enumerated().map {
            "<w:font w:name=\"\(escaped($1.font.family))\"><w:charset w:val=\"00\"/><w:family w:val=\"auto\"/><w:pitch w:val=\"variable\"/>"
                + "<w:embedRegular r:id=\"rId\($0 + 1)\" w:fontKey=\"{\($1.key.uuidString)}\"/></w:font>"
        }.joined() + "</w:fonts>"
        let kind = "application/vnd.openxmlformats-officedocument.wordprocessingml."
        let parts = [("document", "document.main"), ("styles", "styles"), ("settings", "settings"), ("fontTable", "fontTable"), ("footer1", "footer")]
        let types = "\(head)<Types xmlns=\"\(package)/content-types\"><Default Extension=\"rels\" ContentType=\"application/vnd.openxmlformats-package.relationships+xml\"/>"
            + "<Default Extension=\"xml\" ContentType=\"application/xml\"/><Default Extension=\"jpg\" ContentType=\"image/jpeg\"/>"
            + "<Default Extension=\"odttf\" ContentType=\"application/vnd.openxmlformats-officedocument.obfuscatedFont\"/>"
            + parts.map { "<Override PartName=\"/word/\($0.0).xml\" ContentType=\"\(kind)\($0.1)+xml\"/>" }.joined()
            + "<Override PartName=\"/docProps/core.xml\" ContentType=\"application/vnd.openxmlformats-package.core-properties+xml\"/>"
            + "<Override PartName=\"/docProps/custom.xml\" ContentType=\"application/vnd.openxmlformats-officedocument.custom-properties+xml\"/></Types>"
        let core = "\(head)<cp:coreProperties xmlns:cp=\"\(package)/metadata/core-properties\" xmlns:dc=\"http://purl.org/dc/elements/1.1/\" "
            + "xmlns:dcterms=\"http://purl.org/dc/terms/\" xmlns:xsi=\"http://www.w3.org/2001/XMLSchema-instance\"><dc:title>\(escaped(book.title))</dc:title>"
            + "<dc:creator>\(escaped(book.author))</dc:creator><dc:language>\(book.language.rawValue)</dc:language>"
            + "<dcterms:created xsi:type=\"dcterms:W3CDTF\">\(ExportBook.time)</dcterms:created></cp:coreProperties>"
        // Word has no field for the year of a book: it goes to the user's own properties.
        let year = book.year.isEmpty ? "" : "<property fmtid=\"{D5CDD505-2E9C-101B-9397-08002B2CF9AE}\" pid=\"2\" name=\"Year\"><vt:lpwstr>\(book.year)</vt:lpwstr></property>"
        let custom = "\(head)<Properties xmlns=\"\(office)/custom-properties\" xmlns:vt=\"\(office)/docPropsVTypes\">\(year)</Properties>"

        // The numbers are used above: rId4 is the footer, rId5 the first picture.
        var links = [("styles", "styles.xml"), ("settings", "settings.xml"), ("fontTable", "fontTable.xml"), ("footer", "footer1.xml")]
            .map { ("\(office)/relationships/\($0.0)", $0.1) }
        links += pictures.indices.map { ("\(office)/relationships/image", "media/picture\($0 + 1).jpg") }

        var zip = ZipArchive()
        zip.add("[Content_Types].xml", types)
        zip.add("_rels/.rels", relations([
            ("\(office)/relationships/officeDocument", "word/document.xml"), ("\(package)/relationships/metadata/core-properties", "docProps/core.xml"),
            ("\(office)/relationships/custom-properties", "docProps/custom.xml"),
        ]))
        zip.add("docProps/core.xml", core)
        zip.add("docProps/custom.xml", custom)
        zip.add("word/document.xml", document)
        zip.add("word/styles.xml", styles)
        zip.add("word/settings.xml", "\(head)<w:settings \(word)><w:embedTrueTypeFonts/></w:settings>")
        zip.add("word/fontTable.xml", fontTable)
        zip.add("word/footer1.xml", footer)
        zip.add("word/_rels/document.xml.rels", relations(links))
        for (i, picture) in pictures.enumerated() { zip.add("word/media/picture\(i + 1).jpg", picture) }
        zip.add("word/_rels/fontTable.xml.rels", relations(embedded.indices.map { ("\(office)/relationships/font", "fonts/font\($0 + 1).odttf") }))
        for (i, item) in embedded.enumerated() {
            zip.add("word/fonts/font\(i + 1).odttf", hidden(font: try Data(contentsOf: item.font.file), key: item.key))
        }
        return zip.finished()
    }
}
