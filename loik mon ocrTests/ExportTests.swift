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
