import Foundation
import Testing
@testable import MonCore

@MainActor @Suite("Chapters")
struct ChapterTests {
    private static let titles = ["ဝၚ်မန်မွဲစံၚ်", "လိက်ပတ်ခေတ်တြေံ", "ဘာသာကဵုယေန်သၞၚ်", "မူဟိုတ်ဓရ်ပတှေ်ဂှ်", "ကၠောန်သဘၚ်ကၞာ"]

    /// A book with a cover, a table of contents on page 3, and the text from page 5 on: printed page 1 is page 5.
    private func pages(_ contents: [String], change: (Int, inout [TextBlock]) -> Void = { _, _ in }) -> [ContentsFinder.Page] {
        (1...40).map { number in
            var blocks = [TextBlock(text: "ပ္ဍဲအခိၚ်ဂှ် မၞိဟ်ဂမၠိုၚ် အာကၠုၚ် \(number)"), TextBlock(text: "ညးတအ်ဂှ် ဟီုဂးရ \(number)")]
            if number == 3 { blocks = contents.map { TextBlock(text: $0) } }
            if number >= 5, (number - 5) % 7 == 0, case let i = (number - 5) / 7, i < Self.titles.count {
                blocks.insert(TextBlock(text: Self.titles[i], place: Placement(label: "Section-Header")), at: 0)
            }
            change(number, &blocks)
            return ContentsFinder.Page(key: PageKey(file: 1, page: number), number: number, blocks: blocks)
        }
    }

    private func starts(_ result: ContentsFinder.Result) -> [String] { result.starts.map { "\($0.key.page)/\($0.block.map { "\($0)" } ?? "-") \($0.title)" } }
    private let expected = ["5/0 ", "12/0 ", "19/0 ", "26/0 ", "33/0 "]
    private var numbers: [String] { ["၁", "၈", "၁၅", "၂၂", "၂၉"] }

    @Test("Tables of contents are printed in many ways", arguments: 0..<6)
    func layouts(_ kind: Int) {
        let titles = Self.titles, numbers = numbers
        let contents: [String] = switch kind {
        case 0: ["မာတိကာ"] + zip(titles, numbers).map { "\($0) .......... \($1)" }
        case 1: ["မာတိကာ", zip(titles, numbers).map { "\($0) ----- \($1)" }.joined(separator: "\n")]
        case 2: ["မာတိကာ", "| စဉ် | ခေါင်းစဉ် | စာမျက်နှာ |\n" + zip(titles, numbers).enumerated().map { "| \($0 + 1) | \($1.0) | \($1.1) |" }.joined(separator: "\n")]
        case 3: ["မာတိကာ"] + titles + numbers  // two columns
        case 4: ["CONTENTS", zip(titles, numbers).map { "\($0) … \($1)" }.joined(separator: " ")]
        default: ["မာတိကာ"] + zip(titles, numbers).enumerated().map { "\($0 + 1)။ \($1.0) \($1.1)-\($1.1)" }
        }
        let result = ContentsFinder.find(in: pages(contents))
        #expect(result.pages.map(\.page) == [3])
        #expect(result.starts.map(\.key.page) == [5, 12, 19, 26, 33] && result.starts.allSatisfy { $0.block == 0 }, "\(starts(result))")
        #expect(zip(result.starts, titles).allSatisfy { $0.title.hasSuffix($1) }, "\(starts(result))")
    }

    @Test("Reading mistakes, titles that come more than once, and titles that are not in the text")
    func hard() {
        let contents = ["မာတိကာ"] + zip(Self.titles, numbers).map { "\($0) ... \($1)" }
        let result = ContentsFinder.find(in: pages(contents) { number, blocks in
            if number == 12 { blocks[0].text = "၂။ လိက်ပတ်ခေတ်တြေ" }
            if number == 9 || number == 30 { blocks.append(TextBlock(text: Self.titles[2])) }  // mentioned before and after
            if number == 26 { blocks.removeFirst() }  // it was a picture
        })
        #expect(starts(result) == ["5/0 \(Self.titles[0])", "12/0 \(Self.titles[1])", "19/0 \(Self.titles[2])", "26/- \(Self.titles[3])", "33/0 \(Self.titles[4])"])
    }

    @Test("A line of stars is no title, although it stands right above one")
    func stars() {
        let contents = ["မာတိကာ"] + zip(Self.titles, numbers).map { "\($0) ... \($1)" }
        let result = ContentsFinder.find(in: pages(contents) { number, blocks in
            if number == 19 { blocks.insert(TextBlock(text: "* * *", place: Placement(label: "Section-Header")), at: 0) }
        })
        #expect(result.starts.map(\.block) == [0, 0, 1, 0, 0] && result.missing.isEmpty, "\(starts(result))")
    }

    @Test("A title can be in the first line of its paragraph", arguments: [1, 30])
    func runIn(_ length: Int) async throws {
        let text = String(repeating: "ပ္ဍဲအခိၚ်ဂှ် မၞိဟ်အာကၠုၚ်။ ", count: length).trimmed
        let shop = try Workshop()
        defer { shop.clean() }
        await shop.reader.set { page in
            if page == 1 { return "<p>မာတိကာ</p><p>ဝၚ်မန်မွဲစံၚ် ... ၁<br>လိက်ပတ်ခေတ်တြေံ ... ၃<br>ဘာသာကဵုယေန်သၞၚ် ... ၅</p>" }
            return [2: "<p>ဝၚ်မန်မွဲစံၚ်</p>", 4: "<p>လိက်ပတ်ခေတ်တြေံ။ ။ \(text)</p>", 6: "<p>ဘာသာကဵုယေန်သၞၚ်။ ။</p>"][page, default: ""] + "<p>ပ္ဍဲအခိၚ်ဂှ်</p>"
        }
        let document = try await shop.document()
        try await shop.read(document)
        try await shop.wait("chapters") { document.chapters.count == 3 }
        let isAbove = document.chapters.map { document.pages[$0.id.key]?.blocks[$0.id.block].place.chapter?.isAbove }
        #expect(document.chapters.map(\.title) == ["ဝၚ်မန်မွဲစံၚ်", "လိက်ပတ်ခေတ်တြေံ", "ဘာသာကဵုယေန်သၞၚ်။ ။"])
        #expect(isAbove == [false, true, false])  // the last one has nothing after its title
    }

    @Test("A title above a paragraph does not make a heading of it")
    func above() {
        var page = Page(status: .read)
        page.text = "လိက်ပတ်ခေတ်တြေံ\n\nပ္ဍဲအခိၚ်ဂှ်"
        page.setChapter(ChapterMark(title: "ခေတ်", isAbove: true), block: 0)
        page.setChapter(ChapterMark(), block: 1)
        #expect(page.blocks.map(\.isHeading) == [false, true] && page.chapterMarks.map(\.block) == [0, 1])
    }

    @Test("The title goes above a long paragraph, although its first line is the title")
    func longParagraph() async throws {
        let text = String(repeating: "ပ္ဍဲအခိၚ်ဂှ် မၞိဟ်အာကၠုၚ်။ ", count: 30).trimmed
        let shop = try Workshop()
        defer { shop.clean() }
        await shop.reader.set { page in
            if page == 1 { return "<p>မာတိကာ</p><p>ဝၚ်မန်မွဲစံၚ် ... ၁<br>လိက်ပတ်ခေတ်တြေံ ... ၃<br>ဘာသာကဵုယေန်သၞၚ် ... ၅</p>" }
            return [2: "<p>ဝၚ်မန်မွဲစံၚ်</p>", 4: "<p>လိက်ပတ်ခေတ်တြေံ<br>\(text)</p>", 6: "<p>ဘာသာကဵုယေန်သၞၚ်</p>"][page, default: ""] + "<p>ပ္ဍဲအခိၚ်ဂှ်</p>"
        }
        let document = try await shop.document()
        try await shop.read(document)
        try await shop.wait("chapters") { document.chapters.count == 3 }
        #expect(document.chapters[1].title == "လိက်ပတ်ခေတ်တြေံ" && document.pages[document.chapters[1].id.key]?.blocks[0].place.chapter?.isAbove == true)
    }

    @Test("Letters as page numbers, titles in two paragraphs, and titles only at the top of the page")
    func letters() {
        let titles = Self.titles
        let contents = ["ခ မာတိကာ", "၁။ နိဒါန်လိက်ဝွံ - ဂ\n၂။ ဂလာန်ဂုဏ် (တၠပညာ) - စ\n၃။ \(titles[0]) - ၁\n၄။ \(titles[1]) - ၈", "၅။ ဘာသာကဵု", "ယေန်သၞၚ် - ၁၅", "၆။ ဂလာန်လက်ကရဴ - ရ၁"]
        func header(_ text: String) -> TextBlock { TextBlock(text: text, place: Placement(label: "Page-Header")) }
        let result = ContentsFinder.find(in: pages(contents) { number, blocks in
            switch number {
            case 5: blocks[0] = header("နိဒါန်လိက်ဝွံ ဂ")
            case 6: blocks.insert(header("ဃ နိဒါန်လိက်ဝွံ"), at: 0)
            case 8: blocks.insert(header("ဂလာန်ဂုဏ် ၄"), at: 0)
            case 11: blocks.insert(TextBlock(text: titles[0]), at: 1)
            case 12: blocks.removeFirst()
            case 18: blocks.insert(TextBlock(text: titles[1]), at: 0)
            case 19: blocks.removeFirst()
            case 25: blocks.insert(TextBlock(text: titles[2]), at: 0)
            default: break
            }
        })
        #expect(starts(result) == ["5/0 ၁။ နိဒါန်လိက်ဝွံ", "8/0 ၂။ ဂလာန်ဂုဏ် (တၠပညာ)", "11/1 ၃။ \(titles[0])", "18/0 ၄။ \(titles[1])", "25/0 ၅။ ဘာသာကဵု ယေန်သၞၚ်"])
        #expect(result.missing == ["၆။ ဂလာန်လက်ကရဴ"])
        #expect(["ရ၄", "၁ဝ", "ဂ", "xiv"].map { PrintedPage.number(PageRange.plainDigits($0)) } == [74, 10, PrintedPage.front + 3, PrintedPage.front + 14])
    }

    @Test("The word alone is no table of contents, and neither is a list of numbers")
    func noTable() {
        #expect(ContentsFinder.find(in: pages(["နမော တဿ", "မာတိကာ", "1"])) == .init())
        #expect(ContentsFinder.find(in: pages((1...9).map { "က \($0 * 7 % 10)" })) == .init())
    }

    @Test("Marks stay with their paragraph through editing, reading again, and on disk")
    func marks() async throws {
        let shop = try Workshop()
        defer { shop.clean() }
        await shop.reader.set { page in
            if page == 1 { return "<p>မာတိကာ</p><p>ဝၚ်မန်မွဲစံၚ် ... ၁<br>လိက်ပတ်ခေတ်တြေံ ... ၃<br>ဘာသာကဵုယေန်သၞၚ် ... ၅</p>" }
            return [2: "<p>ဝၚ်မန်မွဲစံၚ်</p>", 4: "<p>လိက်ပတ်ခေတ်တြေံ</p>", 6: "<p>ဘာသာကဵုယေန်သၞၚ်</p>"][page, default: ""] + "<p>ပ္ဍဲအခိၚ်ဂှ်</p>"
        }
        let document = try await shop.document()
        try await shop.read(document)
        try await shop.wait("chapters") { document.chapters.count == 3 }
        #expect(document.chapters.map(\.id.key.page) == [2, 4, 6] && document.info.chapterSearch?.contents == [PageKey(file: 1, page: 1)])
        #expect(document.pages[PageKey(file: 1, page: 2)]?.isEdited == false)
        try await shop.wait("places") { document.pages.values.allSatisfy { $0.layout != nil } }
        #expect(document.chapters.count == 3)

        let key = PageKey(file: 1, page: 4), editor = PageEditor(key, of: document, library: shop.library, reading: shop.service)
        #expect(editor.blocks[0].content.place.chapter != nil && editor.blocks[0].content.isHeading)
        #expect(editor.split(editor.blocks[0].id, at: 5))
        editor.saveNow()
        #expect(document.chapters.map(\.id) == [.init(key: PageKey(file: 1, page: 2), block: 0), .init(key: key, block: 0), .init(key: PageKey(file: 1, page: 6), block: 0)])
        editor.undo()
        editor.toggleChapter(editor.blocks[1].id)
        #expect(document.chapters.map(\.title) == ["ဝၚ်မန်မွဲစံၚ်", "လိက်ပတ်ခေတ်တြေံ", "ပ္ဍဲအခိၚ်ဂှ်", "ဘာသာကဵုယေန်သၞၚ်"])
        editor.toggleChapter(editor.blocks[1].id)

        shop.library.setChapter(document.chapters[1].id, title: "ခေတ်တြေံ", level: 2, in: document)
        shop.service.readAgain(key, turn: 0, cutsMargins: true, of: document)
        try await shop.wait("again") { document.pages[key]?.again == nil && document.info.state == .done }
        #expect(document.chapters[1].title == "ခေတ်တြေံ" && document.chapters[1].level == 2)
        let copy = Library(folder: shop.library.folder)
        await copy.load()
        #expect(copy.documents[0].chapters == document.chapters)

        shop.library.removeAllChapters(from: document)
        #expect(document.chapters.isEmpty)
        shop.library.undoChapters(in: document)
        #expect(document.chapters == copy.documents[0].chapters)
        #expect(await shop.library.findChapters(in: document) && document.chapters.map(\.level) == [1, 1, 1])
        shop.library.removeChapter(document.chapters[0].id, from: document)
        shop.library.addChapter("အခန်း", on: PageKey(file: 1, page: 2), block: nil, in: document)
        #expect(document.chapters[0].title == "အခန်း" && document.pages[PageKey(file: 1, page: 2)]?.blocks[0].place.chapter?.isAbove == true)
    }

    /// A folder with books as text files, "===== PDF page 12 =====" before each page.
    @Test("Real books, when there are some", .enabled(if: ProcessInfo.processInfo.environment["LOIKMON_BOOKS"] != nil))
    func realBooks() throws {
        let folder = URL(filePath: ProcessInfo.processInfo.environment["LOIKMON_BOOKS"] ?? "")
        for file in try FileManager.default.contentsOfDirectory(at: folder, includingPropertiesForKeys: nil) where file.pathExtension == "txt" {
            let parts = try String(contentsOf: file, encoding: .utf8).components(separatedBy: "===== PDF page ").dropFirst()
            let pages = parts.compactMap { part -> ContentsFinder.Page? in
                guard let number = Int(part.prefix { $0.isNumber }), let end = part.range(of: "=====") else { return nil }
                return .init(key: PageKey(file: 1, page: number), number: number, blocks: ModelAnswer.paragraphs(of: String(part[end.upperBound...])).map { TextBlock(text: $0) })
            }
            let result = ContentsFinder.find(in: pages)
            print("☆ \(file.lastPathComponent): \(pages.count) pages, contents \(result.pages.map(\.page))")
            for start in starts(result) { print("☆   \(start)") }
            for title in result.missing { print("☆   missing: \(title)") }
        }
    }
}
