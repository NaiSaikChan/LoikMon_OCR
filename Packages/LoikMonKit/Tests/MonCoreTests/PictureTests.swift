import Foundation
import Testing
@testable import MonCore

@MainActor @Suite("Pictures on pages")
struct PictureTests {
    private static let photo = PageBox(300, 600, 700, 900)

    private func page(_ layout: [LayoutBlock], _ text: String) -> Page {
        var page = Page(status: .read)
        (page.text, page.read, page.layout) = (text, text, layout)
        return page
    }

    private func block(_ label: String, _ box: PageBox, _ count: Int = 0) -> LayoutBlock { LayoutBlock(label: label, box: box, count: count) }

    @Test("A picture stands between the paragraphs that are printed around it")
    func order() {
        let long = String(repeating: "x", count: 60), short = "caption"
        let layout = [
            block("Text", PageBox(100, 100, 900, 200), 60), block("Image", PageBox(100, 220, 400, 500)), block("Image", PageBox(500, 220, 800, 500)),
            block("Image", PageBox(520, 240, 700, 400)), block("Caption", PageBox(100, 510, 900, 530), 7), block("Text", PageBox(100, 600, 900, 700), 60),
        ]
        var page = page(layout, [long, short, long].joined(separator: "\n\n"))
        #expect(page.blocks.map(\.isPicture) == [false, true, true, false, false])
        #expect(!page.isEdited)
        // Correcting the text keeps them, and moving one is remembered.
        var blocks = page.blocks
        blocks[0].text = "new\n\nparagraphs"
        page.setBlocks(blocks)
        #expect(page.blocks.map(\.isPicture) == [false, false, true, true, false, false])
        blocks = page.blocks
        blocks.insert(blocks.remove(at: 2), at: 0)
        page.setBlocks(blocks)
        #expect(page.pictures?.map(\.paragraphs) == [0, 2] && page.isEdited)
        #expect(page.blocks == blocks)
        page.setBlocks(blocks.filter { !$0.isPicture })
        #expect(page.pictures == [] && page.blocks.count == 4)
        #expect(page.text == "new\n\nparagraphs\n\n\(short)\n\n\(long)")
    }

    @Test("A page with only a picture, and a page that is stored without the new value")
    func alone() throws {
        #expect(page([block("Image", Self.photo)], "").blocks == [TextBlock(picture: Self.photo)])
        let old = try JSONDecoder().decode(Page.self, from: JSONEncoder().encode(page([], "text")))
        #expect(old.pictures == nil && old.blocks.count == 1)
    }

    @Test("The edges of a picture are found on white and on gray paper", arguments: [255, 190])
    func edges(paper: Int) {
        var image = GrayImage(width: 500, height: 1000, pixels: [UInt8](repeating: UInt8(paper), count: 500_000))
        func fill(_ x: Range<Int>, _ y: Range<Int>, _ value: UInt8) { for y in y { for x in x { image.pixels[y * 500 + x] = value } } }
        fill(100..<400, 300..<600, 90)
        fill(100..<400, 607..<615, 20)  // the line of text below it
        let edges = PictureEdges(image), real = PageBox(200, 300, 800, 600)
        #expect(edges.fitted(PageBox(208, 306, 790, 595)) == real)
        #expect(edges.fitted(PageBox(190, 292, 808, 604)) == real)
        #expect(edges.fitted(real) == real)
        // The model is far off: its box stays.
        #expect(edges.fitted(PageBox(300, 400, 700, 500)) == PageBox(300, 400, 700, 500))
    }

    @Test("Pictures that arrive while the user types, and undo afterwards")
    func arriving() async throws {
        let shop = try Workshop()
        defer { shop.clean() }
        await shop.reader.show(Self.photo)
        await shop.reader.set { _ in "<p>one two three</p><p>four</p>" }
        let document = try await shop.document(chosen: "1-2")
        try await shop.read(document)
        try await shop.wait("pictures") { document.pages[document.keys[0]]?.layout != nil }
        let found = try #require(document.pages[document.keys[0]]?.layout)
        document.pages[document.keys[0]]?.layout = nil
        let editor = PageEditor(document.keys[0], of: document, library: shop.library, reading: shop.service)
        #expect(editor.blocks.count == 2)  // the pictures are not there yet
        editor.setText("one two", of: editor.blocks[0].id)
        shop.library.storeLayout(found, document.keys[0], of: document)
        editor.pageChanged()
        #expect(editor.blocks.map(\.content.isPicture) == [false, true, false] && editor.blocks[0].plainText == "one two")
        let photo = editor.blocks[1]
        #expect(!editor.canJoin(editor.blocks[2].id) && !editor.canJoin(photo.id))
        #expect(editor.moveCursor(from: editor.blocks[0].id, by: 1) && editor.cursor?.block == editor.blocks[2].id)
        editor.undo()
        #expect(editor.blocks.map(\.content.isPicture) == [false, true, false] && editor.blocks[0].plainText == "one two three")
        editor.saveNow()
        #expect(document.pages[document.keys[0]]?.pictures == nil)

        editor.remove(photo.id)
        #expect(editor.notice == .pictureRemoved)
        editor.undo()
        #expect(editor.notice == nil)  // its button would undo one more step
        editor.remove(photo.id)
        editor.saveNow()
        #expect(document.pages[document.keys[0]]?.pictures == [] && document.pages[document.keys[0]]?.isEdited == true)
        editor.addPicture(PageBox(0, 950, 500, 1000))
        editor.saveNow()
        #expect(document.pages[document.keys[0]]?.pictures?.map(\.paragraphs) == [2])
        shop.library.restore(document.keys[0], of: document)
        editor.pageChanged()
        #expect(editor.blocks.map(\.content.isPicture) == [false, true, false])
        editor.clear()
        #expect(editor.blocks.count == 1 && document.pages[document.keys[0]]?.blocks.isEmpty == true)
    }

    @Test("A block drawn on a picture replaces it, a larger one does not")
    func drawing() async throws {
        let shop = try Workshop()
        defer { shop.clean() }
        await shop.reader.show(PageBox(300, 210, 500, 290))
        let document = try await shop.document(chosen: "1")
        try await shop.read(document)
        try await shop.wait("pictures") { document.pages[document.keys[0]]?.layout != nil }
        let editor = PageEditor(document.keys[0], of: document, library: shop.library, reading: shop.service)
        let picture = try #require(editor.blocks.first { $0.content.isPicture }).content.place.boxes[0]
        editor.draw(PageBox(50, 50, 950, 950))
        try await shop.wait("block") { !editor.blocks.contains(where: \.isBeingRead) }
        #expect(editor.blocks.map(\.content.isPicture).sorted { $0 && !$1 } == [true, false])
        editor.draw(picture)
        try await shop.wait("block") { !editor.blocks.contains(where: \.isBeingRead) }
        #expect(!editor.blocks.contains { $0.content.isPicture })
    }

    @Test("Pictures are looked for before an export, also when the model was closed")
    func waiting() async throws {
        let shop = try Workshop()
        defer { shop.clean() }
        await shop.reader.show(Self.photo)
        let document = try await shop.document(chosen: "1-6")
        try await shop.read(document)
        await shop.service.close()
        for key in document.keys { document.pages[key]?.layout = nil }
        await shop.reader.set(delay: .milliseconds(300))  // the pages that the model has right now are not done
        await shop.service.findPictures(document.keys, of: document)
        #expect(shop.service.withoutPictures(document.keys, of: document).isEmpty)
        #expect(document.keys.allSatisfy { document.pages[$0]?.blocks.contains(where: \.isPicture) == true })
    }

    @Test("Pictures in Word and EPUB files; those beside each other stay so")
    func export() throws {
        let boxes = [PageBox(100, 200, 400, 400), PageBox(450, 210, 900, 390), PageBox(200, 600, 800, 900)]
        let jpeg = try Data(contentsOf: #require(Bundle.module.url(forResource: "picture", withExtension: "jpg", subdirectory: "Fixtures")))
        let pictures = Dictionary(uniqueKeysWithValues: boxes.map { ($0, ExportPicture(jpeg: jpeg, width: 60, height: 40, share: Double($0.width) / 1000)) })
        let blocks = [TextBlock(text: "before"), TextBlock(picture: boxes[0]), TextBlock(picture: boxes[1]), TextBlock(picture: boxes[2]), TextBlock(text: "after")]
        let missing = TextBlock(picture: PageBox(0, 0, 10, 10))
        var book = ExportBook(title: "p", pages: [.init(name: "1", blocks: blocks + [missing], pictures: pictures), .init(name: "2", blocks: [missing])])
        #expect(book.pages.count == 1 && book.pages[0].parts.count == 4)
        book.cover = (jpeg, 60, 40)
        #expect(String(decoding: TextExport.data(book), as: UTF8.self) == "before\n\nafter\n")
        let sizes = ExportPart.sizes(of: [pictures[boxes[0]]!, pictures[boxes[1]]!], sheet: 595, width: 465, height: 600, gap: 8)
        #expect(sizes[0].width + sizes[1].width + 8 <= 465.01 && abs(sizes[0].width / sizes[1].width - 300.0 / 450) < 0.01)
        let word = try WordExport.data(book), epub = try EPUBExport.data(book)
        #expect(word.range(of: Data("word/media/picture4.jpg".utf8)) != nil && epub.range(of: Data("OEBPS/picture3.jpg".utf8)) != nil)
        if let folder = ProcessInfo.processInfo.environment["LOIKMON_EXPORT"] {
            try word.write(to: URL(filePath: folder).appending(path: "pictures.docx"))
            try epub.write(to: URL(filePath: folder).appending(path: "pictures.epub"))
        }
    }
}
