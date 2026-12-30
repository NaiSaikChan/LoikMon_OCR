import Foundation
import Testing
@testable import MonCore

@MainActor @Suite("Library and reading")
struct ReadingTests {
    @Test("A PDF is read, placed, kept on disk and found again")
    func readsBook() async throws {
        let shop = try Workshop(source: StandInSource(blank: [3]))
        defer { shop.clean() }
        let document = try await shop.document(chosen: "၁-၅")
        #expect(document.title == "ကျမ်း" && document.keys.count == 5 && document.waiting.count == 5)
        try await shop.read(document)
        #expect(document.info.state == .done && document.readCount == 5)
        #expect(document.pages[PageKey(file: 1, page: 3)]?.status == .blank)
        let key = PageKey(file: 1, page: 2)
        #expect(document.pages[key]?.text == "စာမျက်နှာ 2\n\nsecond")
        try await shop.wait("places") { document.pages[key]?.layout != nil }
        #expect(document.pages[key]?.blocks.map(\.isHeading) == [true, false])
        #expect(document.pages[key]?.blocks[1].place.boxes == [PageBox(100, 300, 900, 400)])

        let again = Library(folder: shop.library.folder)
        await again.load()
        #expect(again.documents.count == 1 && again.documents[0].pages == document.pages && again.documents[0].info.files == document.info.files)
        shop.library.delete(document)
        #expect(shop.library.documents.isEmpty && !FileManager.default.fileExists(atPath: document.folder.path))
    }

    @Test("A damaged page does not stop the others")
    func damagedPage() async throws {
        let shop = try Workshop(source: StandInSource(damaged: [2]))
        defer { shop.clean() }
        let document = try await shop.document(chosen: "1-4")
        try await shop.read(document)
        #expect(document.info.state == .done)
        #expect(document.keys.map { document.pages[$0]?.status } == [.read, .failed, .read, .read])
        #expect(document.doubtful == [PageKey(file: 1, page: 2)])
    }

    @Test("Too little memory: fewer pages at once, and a clear reason when even one is too much")
    func smallMemory() async throws {
        let shop = try Workshop()
        defer { shop.clean() }
        await shop.reader.set(most: 2)
        let document = try await shop.document(chosen: "1-6")
        try await shop.read(document)
        #expect(document.info.state == .done && document.readCount == 6)
        #expect(await shop.reader.groups.allSatisfy { $0 <= 2 })
        await shop.reader.set(most: 0)
        shop.service.readAgain(document.keys[0], turn: 90, cutsMargins: true, of: document)
        try await shop.wait("failure") { document.info.state == .failed }
        #expect(document.info.problem == .memory && document.pages[document.keys[0]]?.text.isEmpty == false)
    }

    @Test("Pausing keeps what was read, and going on reads only the rest")
    func pause() async throws {
        let shop = try Workshop()
        defer { shop.clean() }
        await shop.reader.set(most: 2, delay: .milliseconds(60))
        let document = try await shop.document()
        shop.service.start(document)
        try await shop.wait("first pages") { document.readCount > 0 }
        shop.service.pause(document)
        try await shop.wait("rest") { shop.service.activity == .idle }
        let count = document.readCount
        #expect(document.info.state == .paused && (1..<12).contains(count))
        try await shop.read(document)
        #expect(document.readCount == 12)
    }

    @Test("Pages whose length is odd are read in halves, or pointed out")
    func oddLength() async throws {
        let shop = try Workshop(source: StandInSource(inside: 400))
        defer { shop.clean() }
        await shop.reader.set { page in "<p>\((0..<(page == 4 ? 50 : 100)).map { "က\($0 % 7)ခဂ" }.joined(separator: " "))</p>" }
        let document = try await shop.document()
        try await shop.read(document)
        #expect(document.pages[PageKey(file: 1, page: 4)]?.warning == .missing)
        #expect(document.doubtful.count == 1)
    }

    @Test("A drawn block is read at once, and replaces what it covers")
    func drawing() async throws {
        let shop = try Workshop()
        defer { shop.clean() }
        let document = try await shop.document(chosen: "1-2")
        try await shop.read(document)
        let key = document.keys[0]
        try await shop.wait("places") { document.pages[key]?.layout != nil }
        let editor = PageEditor(key, of: document, library: shop.library, reading: shop.service)
        #expect(editor.blocks.count == 2)
        editor.draw(PageBox(90, 290, 910, 410))
        #expect(editor.blocks.count == 3 && editor.blocks[1].isBeingRead)
        try await shop.wait("block") { !editor.blocks.contains(where: \.isBeingRead) }
        #expect(editor.blocks.map(\.content.text) == ["စာမျက်နှာ 1", "drawn"])
        #expect(editor.notice == .replacedBlocks(1))
        editor.undo()
        #expect(editor.blocks.map(\.content.text) == ["စာမျက်နှာ 1", "second"])
        editor.redo()
        editor.saveNow()
        #expect(document.pages[key]?.text == "စာမျက်နှာ 1\n\ndrawn")

        // A page that was not read yet is from then on read by its drawn blocks only.
        let other = try await shop.document()
        let page = PageEditor(other.keys[5], of: other, library: shop.library, reading: shop.service)
        page.draw(PageBox(0, 0, 500, 500))
        try await shop.wait("second block") { page.blocks.first?.isBeingRead == false }
        page.saveNow()
        #expect(other.pages[other.keys[5]]?.status == .drawn && other.pages[other.keys[5]]?.text == "drawn")
    }
}
