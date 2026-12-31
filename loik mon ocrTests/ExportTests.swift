import MonCore
import PDFKit
import Testing
@testable import loik_mon_ocr

@Suite("PDF export")
struct ExportTests {
    private static let text = "ဘာသာမန်ဂှ် ဒှ်ဘာသာမွဲ မဆေၚ်စပ် ကဵု မန်ခမေန်။ "

    private func book() -> ExportBook {
        let long = String(repeating: Self.text, count: 80)
        var book = ExportBook(
            title: "လိက်မန်",
            pages: [
                .init(name: "1", blocks: [TextBlock(text: "ကဏ္ဍ မွဲ", place: Placement(label: "Section-Header")), TextBlock(text: long)]),
                .init(name: "2", blocks: [TextBlock(text: TextTable.text(of: [["က", "ka"], ["ခ", "kha"]])), TextBlock(text: "plain <b>bold</b> <i>slanted</i> end")]),
            ])
        (book.author, book.startsPages) = ("နာဲ", true)
        return book
    }

    @Test("Pages, title, headings and the letters themselves are in the file")
    func contents() throws {
        AppFont.register()
        let document = try #require(PDFDocument(data: PDFExport.data(book())))
        #expect(document.pageCount == 3)  // the long text needs two
        #expect(document.documentAttributes?[PDFDocumentAttribute.titleAttribute] as? String == "လိက်မန်")
        #expect(document.outlineRoot?.numberOfChildren == 1)
        #expect(document.page(at: 2)?.string?.contains("bold") == true)
    }

    @Test("With chapters, the outline has only them, and their parts under them")
    func chapters() throws {
        AppFont.register()
        func heading(_ text: String, _ mark: ChapterMark?) -> TextBlock { TextBlock(text: text, place: Placement(label: "Section-Header", chapter: mark)) }
        let pages = [
            ExportBook.Page(name: "1", blocks: [heading("no chapter", nil), heading("one", ChapterMark()), heading("part", ChapterMark(level: 2))]),
            ExportBook.Page(name: "2", blocks: [TextBlock(text: "text", place: Placement(chapter: ChapterMark(title: "two", isAbove: true)))]),
        ]
        var book = ExportBook(title: "p", pages: pages)
        book.startsPages = true
        let document = try #require(PDFDocument(data: PDFExport.data(book))), root = try #require(document.outlineRoot)
        #expect((0..<root.numberOfChildren).compactMap { root.child(at: $0)?.label } == ["one", "two"])
        #expect(root.child(at: 0)?.child(at: 0)?.label == "part" && document.page(at: 1)?.string?.contains("two") == true)
        #expect(root.child(at: 1)?.destination?.page == document.page(at: 1))
    }

    @Test("Pictures are in the PDF, and one that does not fit goes to the next page")
    func pictures() throws {
        let image = NSImage(size: CGSize(width: 60, height: 90), flipped: false) { NSColor.blue.setFill(); $0.fill(); return true }
        let bitmap = try #require(image.tiffRepresentation.flatMap(NSBitmapImageRep.init))
        let jpeg = try #require(bitmap.representation(using: .jpeg, properties: [:]))
        let boxes = [PageBox(100, 100, 700, 600), PageBox(100, 610, 700, 990)]
        let picture = ExportPicture(jpeg: jpeg, width: bitmap.pixelsWide, height: bitmap.pixelsHigh, share: 0.6)
        let blocks = [TextBlock(text: "text"), TextBlock(picture: boxes[0]), TextBlock(picture: boxes[1])]
        let page = ExportBook.Page(name: "1", blocks: blocks, pictures: [boxes[0]: picture, boxes[1]: picture])
        let document = try #require(PDFDocument(data: PDFExport.data(ExportBook(title: "p", pages: [page]))))
        #expect(document.pageCount == 2)
        for i in 0..<2 {
            let shown = try #require(document.page(at: i)?.thumbnail(of: CGSize(width: 300, height: 424), for: .mediaBox).tiffRepresentation.flatMap(NSBitmapImageRep.init))
            let color = try #require(shown.colorAt(x: shown.pixelsWide / 2, y: shown.pixelsHigh / 3)?.usingColorSpace(.deviceRGB))
            #expect(color.blueComponent > 0.7 && color.redComponent < 0.5)
        }

        // A heading goes to the next page together with its picture.
        let heading = TextBlock(text: "Heading", place: Placement(label: "Section-Header", boxes: []))
        let titled = ExportBook.Page(name: "1", blocks: [TextBlock(text: String(repeating: "text\n", count: 15)), heading, heading, blocks[1]], pictures: [boxes[0]: picture])
        let second = try #require(PDFDocument(data: PDFExport.data(ExportBook(title: "p", pages: [titled]))))
        #expect(second.pageCount == 2 && second.page(at: 0)?.string?.contains("Heading") == false && second.page(at: 1)?.string?.contains("Heading") == true)
    }

    @Test("A caption stays on the page of its picture")
    func caption() throws {
        let image = NSImage(size: CGSize(width: 60, height: 60), flipped: false) { NSColor.blue.setFill(); $0.fill(); return true }
        let jpeg = try #require(image.tiffRepresentation.flatMap(NSBitmapImageRep.init)?.representation(using: .jpeg, properties: [:]))
        let box = PageBox(100, 100, 600, 500)
        let picture = ExportPicture(jpeg: jpeg, width: 60, height: 60, share: 0.5)  // 298 points high
        // From much room under the picture to none, at each number of lines before it.
        for count in 10...20 {
            let blocks = (0..<count).map { TextBlock(text: "line \($0)") } + [TextBlock(picture: box), TextBlock(text: "caption")]
            let book = ExportBook(title: "p", pages: [.init(name: "1", blocks: blocks, pictures: [box: picture])])
            let document = try #require(PDFDocument(data: PDFExport.data(book)))
            let last = try #require(document.page(at: document.pageCount - 1))
            guard document.pageCount == 2, last.string?.contains("caption") == true else { continue }
            let shown = try #require(last.thumbnail(of: CGSize(width: 300, height: 424), for: .mediaBox).tiffRepresentation.flatMap(NSBitmapImageRep.init))
            let color = try #require(shown.colorAt(x: shown.pixelsWide / 2, y: shown.pixelsHigh / 5)?.usingColorSpace(.deviceRGB))
            #expect(color.blueComponent > 0.7 && color.redComponent < 0.5, "\(count) lines before")
        }
    }

    @Test("A tall picture gets a little smaller to stay with its headings and its caption")
    func tallPicture() throws {
        let image = NSImage(size: CGSize(width: 60, height: 90), flipped: false) { NSColor.blue.setFill(); $0.fill(); return true }
        let jpeg = try #require(image.tiffRepresentation.flatMap(NSBitmapImageRep.init)?.representation(using: .jpeg, properties: [:]))
        let box = PageBox(100, 100, 900, 900), heading = TextBlock(text: "Heading", place: Placement(label: "Section-Header", boxes: []))
        let picture = ExportPicture(jpeg: jpeg, width: 60, height: 90, share: 0.7)  // 625 points high, of 718
        let blocks = [TextBlock(text: "before"), heading, heading, TextBlock(picture: box), TextBlock(text: "caption\ncaption"), TextBlock(text: "after")]
        let book = ExportBook(title: "p", pages: [.init(name: "1", blocks: blocks, pictures: [box: picture])])
        let document = try #require(PDFDocument(data: PDFExport.data(book)))
        #expect(document.pageCount == 3)
        let page = try #require(document.page(at: 1)), text = page.string ?? ""
        #expect(text.components(separatedBy: "Heading").count == 3 && text.components(separatedBy: "caption").count == 3)
        let shown = try #require(page.thumbnail(of: CGSize(width: 300, height: 424), for: .mediaBox).tiffRepresentation.flatMap(NSBitmapImageRep.init))
        let color = try #require(shown.colorAt(x: shown.pixelsWide / 2, y: shown.pixelsHigh / 2)?.usingColorSpace(.deviceRGB))
        #expect(color.blueComponent > 0.7 && color.redComponent < 0.5)
    }

    @Test("Lines do not run out of the page")
    func width() throws {
        let document = try #require(PDFDocument(data: PDFExport.data(book())))
        for i in 0..<document.pageCount {
            let page = try #require(document.page(at: i))
            let all = try #require(page.selection(for: page.bounds(for: .mediaBox)))
            #expect(all.bounds(for: page).maxX < 595.28 - 55)
        }
    }
}
