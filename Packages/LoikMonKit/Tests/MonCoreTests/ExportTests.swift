import Foundation
import Testing
@testable import MonCore

@Suite("Export")
struct ExportTests {
    private var book: ExportBook {
        let heading = TextBlock(text: "ခေါင်း & <b>မန်</b>", place: Placement(label: "Section-Header"))
        var book = ExportBook(title: "မန် <1> & 2", pages: [
            .init(name: "1", blocks: [heading, TextBlock(text: "က\nခ (Mon) <i>ဂှ်</i>\u{0B}")]),
            .init(name: "2", blocks: []),
            .init(name: "3", blocks: [TextBlock(text: "| a | b |\n| c | d < e |"), TextBlock(text: "ဥဒါန်")]),
        ])
        (book.author, book.year, book.language) = ("Mi \"A\"", "990", .burmese)
        book.startsPages = true
        book.cover = (Data([0xFF, 0xD8, 0xFF, 0xD9]), 100, 160)
        return book
    }

    @Test("Plain text")
    func text() {
        #expect(String(decoding: TextExport.data(book), as: UTF8.self) == "[1]\n\nခေါင်း & မန်\n\nက\nခ (Mon) ဂှ်\u{0B}\n\n\n[3]\n\n| a | b |\n| c | d < e |\n\nဥဒါန်\n")
    }

    @Test("Word and EPUB files; a folder in LOIKMON_EXPORT gets a copy to look at")
    func archives() throws {
        let word = try WordExport.data(book), epub = try EPUBExport.data(book)
        #expect(word.starts(with: [0x50, 0x4B, 3, 4]) && epub[30..<58] == Data("mimetypeapplication/epub+zip".utf8))
        #expect(ZipArchive.checksum(Data("123456789".utf8)) == 0xCBF4_3926)
        if let folder = ProcessInfo.processInfo.environment["LOIKMON_EXPORT"] {
            try word.write(to: URL(filePath: folder).appending(path: "book.docx"))
            try epub.write(to: URL(filePath: folder).appending(path: "book.epub"))
        }
    }

    @Test("With chapters, only they are in the table of contents, with their parts under them")
    func chapters() throws {
        func heading(_ text: String, _ mark: ChapterMark?) -> TextBlock { TextBlock(text: text, place: Placement(label: "Section-Header", chapter: mark)) }
        var book = ExportBook(title: "မန်", pages: [
            .init(name: "1", blocks: [heading("မာတိကာ", nil), heading("အခန်း (၁)", ChapterMark()), TextBlock(text: "က")]),
            .init(name: "2", blocks: [heading("ခ", ChapterMark(title: "အပိုင်း ခ", level: 2)), TextBlock(text: "ဂ")]),
            .init(name: "3", blocks: [TextBlock(text: "ဃ", place: Placement(chapter: ChapterMark(title: "အခန်း (၂)", isAbove: true)))]),
        ])
        #expect(book.hasChapters && book.pages[2].parts.count == 2)
        let entries = book.pages.flatMap(\.parts).compactMap { if case .text(let block) = $0 { book.contentsEntry(of: block) } else { nil } }
        #expect(entries.map(\.title) == ["အခန်း (၁)", "အပိုင်း ခ", "အခန်း (၂)"] && entries.map(\.level) == [1, 2, 1])
        #expect(ContentsTree.trees([1, 2, 3, 2, 1]) == [.init(index: 0, parts: [.init(index: 1, parts: [.init(index: 2)]), .init(index: 3)]), .init(index: 4)])
        book.font = ExportFont(.padauk)
        if let folder = ProcessInfo.processInfo.environment["LOIKMON_EXPORT"] {
            try WordExport.data(book).write(to: URL(filePath: folder).appending(path: "chapters.docx"))
            try EPUBExport.data(book).write(to: URL(filePath: folder).appending(path: "chapters.epub"))
        }
    }

    @Test("Every font of the app can be used, and Mon letters always have one")
    func fonts() throws {
        let latin = ExportFont(family: "Times \"X\"", file: nil, hasMon: false), local = ExportFont(family: "Mon Y", file: nil, hasMon: true)
        #expect(latin.monFamily == "Pyidaungsu" && latin.embeddedForScripts.map(\.family) == ["Pyidaungsu"])
        #expect(local.monFamily == "Mon Y" && local.embeddedForScripts.isEmpty && local.embeddedAsList.map(\.family) == ["Pyidaungsu"])
        for (name, font) in BundledFont.allCases.map({ ($0.rawValue, ExportFont($0)) }) + [("latin", latin)] {
            var book = book
            book.font = font
            let word = try WordExport.data(book), epub = try EPUBExport.data(book)
            #expect(word.range(of: Data("fonts/font1.odttf".utf8)) != nil && epub.range(of: Data("OEBPS/font1.ttf".utf8)) != nil)
            if let folder = ProcessInfo.processInfo.environment["LOIKMON_EXPORT"] {
                try word.write(to: URL(filePath: folder).appending(path: "\(name).docx"))
                try epub.write(to: URL(filePath: folder).appending(path: "\(name).epub"))
            }
        }
    }

    @Test("The font in a Word file is hidden with its key")
    func hiddenFont() throws {
        let key = try #require(UUID(uuidString: "00010203-0405-0607-0809-0A0B0C0D0E0F"))
        let hidden = WordExport.hidden(font: Data(repeating: 0, count: 40), key: key)
        #expect(Array(hidden) == (0..<32).map { UInt8(15 - $0 % 16) } + [UInt8](repeating: 0, count: 8))
    }

    @Test("File names", arguments: [
        ("a/b: c?.docx", "a b c.docx"), ("  ", "LoikMon OCR.docx"), ("မန်", "မန်.docx"),
    ])
    func names(_ name: String, _ expected: String) {
        #expect(ExportFormat.word.fileName(for: name) == expected)
        #expect(ExportFormat.word.fileName(for: String(repeating: "မန်", count: 100)).utf8.count <= 255)
    }

    @Test("Years")
    func years() {
        #expect(BookDetails.year(from: " ၁၉၉၀ ") == "1990" && BookDetails.year(from: "") == "" && BookDetails.year(from: "19x") == nil)
        #expect(BookDetails.year(from: "20201") == nil)
    }
}
