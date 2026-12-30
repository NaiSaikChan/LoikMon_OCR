import Foundation
import Testing
@testable import MonCore

@MainActor @Suite("Editing")
struct EditingTests {
    private func open(_ shop: Workshop, _ text: String) async throws -> PageEditor {
        await shop.reader.set { _ in text }
        let document = try await shop.document(chosen: "1-3")
        try await shop.read(document)
        return PageEditor(document.keys[0], of: document, library: shop.library, reading: shop.service)
    }

    @Test("Split, join, move, heading, remove, clear, and undo of all of it")
    func paragraphs() async throws {
        let shop = try Workshop()
        defer { shop.clean() }
        let editor = try await open(shop, "<p>one</p><p>four</p>")
        editor.setText("one <b>two</b> three", of: editor.blocks[0].id)
        editor.saveNow()
        let start = editor.blocks
        #expect(editor.split(start[0].id, at: 6))
        #expect(editor.blocks.map(\.content.text) == ["one <b>tw</b>", "<b>o</b> three", "four"])
        #expect(editor.cursor?.block == editor.blocks[1].id)
        #expect(editor.backspaceAtStart(of: editor.blocks[2].id))
        #expect(editor.blocks.map(\.content.text) == ["one <b>tw</b>", "<b>o</b> three four"])
        #expect(editor.cursor?.range.location == 8)
        editor.move(editor.blocks[1].id, by: -1)
        let wasHeading = editor.blocks[0].content.isHeading
        editor.toggleHeading(editor.blocks[0].id)
        #expect(editor.blocks[0].content.isHeading == !wasHeading)
        editor.remove(editor.blocks[1].id)
        editor.clear()
        #expect(editor.blocks.count == 1 && editor.isCleared && editor.page?.text == "")
        while editor.canUndo, editor.blocks != start { editor.undo() }
        #expect(editor.blocks == start && !editor.isCleared)
        while editor.canRedo { editor.redo() }
        #expect(editor.isCleared)
        #expect(!editor.backspaceAtStart(of: editor.blocks[0].id))
    }

    @Test("Typing is one step of undo until there is a pause")
    func typing() async throws {
        let shop = try Workshop()
        defer { shop.clean() }
        let editor = try await open(shop, "<p>က</p>")
        let id = editor.blocks[0].id, start = Date.now
        editor.setText("ကခ", of: id, now: start)
        editor.setText("ကခဂ", of: id, now: start + 0.5)
        editor.setText("ကခဂဃ", of: id, now: start + 9)
        editor.undo()
        #expect(editor.blocks[0].content.text == "ကခဂ")
        editor.undo()
        #expect(editor.blocks[0].content.text == "က")
        editor.setText("က\nခ", of: id)
        #expect(editor.returnPressed(in: id, at: 2) && editor.blocks.count == 2)
        #expect(!editor.returnPressed(in: editor.blocks[1].id, at: 1))
        try await shop.wait("automatic save") { editor.page?.text == "က\n\nခ" }
    }

    @Test("Cells of a table are edited in place")
    func table() async throws {
        let shop = try Workshop()
        defer { shop.clean() }
        let editor = try await open(shop, "<table><tr><td>a</td><td>b</td></tr><tr><td>c</td><td>d</td></tr></table>")
        editor.setCell("x | y", row: 1, column: 0, of: editor.blocks[0].id)
        #expect(TextTable.rows(of: editor.blocks[0].content.text) == [["a", "b"], ["x / y", "d"]])
    }

    @Test("Only the selected block is removed, and it is not offered again")
    func removing() async throws {
        let shop = try Workshop()
        defer { shop.clean() }
        let made = try await open(shop, "<p>one two three</p><p>four</p>"), document = made.document
        try await shop.wait("places") { document.pages[document.keys[0]]?.layout != nil }
        let editor = PageEditor(document.keys[0], of: document, library: shop.library, reading: shop.service)
        #expect(!editor.canRemoveSelection)
        editor.selection = editor.blocks[1].id
        editor.removeSelection()
        #expect(editor.blocks.map(\.plainText) == ["one two three"] && !editor.canRemoveSelection && editor.free.isEmpty)
        editor.saveNow()
        var again = PageEditor(document.keys[0], of: document, library: shop.library, reading: shop.service)
        #expect(again.blocks.count == 1 && again.free.isEmpty)
        editor.undo()
        editor.saveNow()
        #expect(document.pages[document.keys[0]]?.hidden == nil && editor.blocks.count == 2)
        // One that was never read.
        document.pages[document.keys[0]]?.layout?.append(LayoutBlock(label: "Text", box: PageBox(100, 800, 900, 900), count: 300))
        again = PageEditor(document.keys[0], of: document, library: shop.library, reading: shop.service)
        let free = try #require(again.free.first)
        again.removeFree(free.box)
        again.saveNow()
        #expect(again.free.isEmpty && document.pages[document.keys[0]]?.hidden == [free.box])
    }

    @Test("A block drawn before the places are known leaves the other paragraphs their places", arguments: [true, false])
    func drawnEarly(isOpen: Bool) async throws {
        let shop = try Workshop()
        defer { shop.clean() }
        let made = try await open(shop, "<p>one two three</p><p>four</p>"), document = made.document, key = document.keys[0]
        try await shop.wait("places") { document.pages[key]?.layout != nil }
        let layout = try #require(document.pages[key]?.layout), places = document.pages[key]?.blocks.map(\.place)
        document.pages[key]?.layout = nil
        let editor = PageEditor(key, of: document, library: shop.library, reading: shop.service)
        let box = PageBox(100, 700, 900, 800)
        editor.draw(box)
        if isOpen { document.pages[key]?.setLayout(layout) }  // while the block is read
        try await shop.wait("block") { editor.blocks.contains { $0.plainText == "drawn" } }
        editor.saveNow()
        if !isOpen { document.pages[key]?.setLayout(layout) }
        editor.pageChanged()
        #expect(editor.free.isEmpty)
        #expect(editor.blocks.filter { $0.plainText != "drawn" }.map(\.content.place) == places)
        #expect(document.pages[key]?.blocks.first { $0.text == "drawn" }?.place.boxes == [box])
        editor.undo()
        #expect(editor.blocks.map(\.content.place) == places && editor.free.isEmpty)
    }

    @Test("A page that an older version read, and what the user types, get the right order of marks")
    func order() async throws {
        let shop = try Workshop(), wrong = "စ\u{103e}\u{103a}\u{1031}\u{102c} ရ\u{103e}\u{1031}\u{103a}", right = "စ\u{103e}\u{1031}\u{102c}\u{103a} ရ\u{103e}\u{103a}\u{1031}"
        defer { shop.clean() }
        let editor = try await open(shop, "<p>က</p>"), document = editor.document
        document.pages[document.keys[0]]?.text = wrong
        shop.library.save(try #require(document.pages[document.keys[0]]), document.keys[0], of: document)
        let again = Library(folder: shop.library.folder)
        await again.load()
        #expect(same(again.documents[0].pages[document.keys[0]]?.text ?? "", right))
        #expect(shop.library.replace("က", with: wrong, in: document) == 2 && shop.library.find(wrong, in: document).count == 2)
    }

    @Test("Find and replace on all pages, also in bold text")
    func replacing() async throws {
        let shop = try Workshop()
        defer { shop.clean() }
        let editor = try await open(shop, "<p>မန် မန်</p><p>ဘာသာမန်</p>")
        let document = editor.document
        editor.setText("မန် <b>မန်</b>", of: editor.blocks[0].id)
        editor.saveNow()
        #expect(shop.library.find("မန်", in: document).map(\.count) == [3, 3, 3])
        #expect(shop.library.replace("မန်", with: "ဗမာ", in: document) == 9)
        editor.pageChanged()
        #expect(editor.blocks.map(\.content.text) == ["ဗမာ <b>ဗမာ</b>", "ဘာသာဗမာ"])
        shop.library.undoReplacing(in: document)
        #expect(document.pages[document.keys[0]]?.text == "မန် <b>မန်</b>\n\nဘာသာမန်")
        #expect(shop.library.replace("က\nခ", with: "x", in: document) == 0)
    }

    @Test("A new block goes to its place in the order of reading")
    func placeOfNew() {
        func block(_ box: PageBox) -> EditorBlock { EditorBlock(TextBlock(text: "x", place: Placement(boxes: [box]))) }
        let columns = [block(PageBox(50, 100, 450, 300)), block(PageBox(50, 500, 450, 700)), block(PageBox(550, 100, 950, 300))]
        #expect(PageEditor.position(of: PageBox(50, 350, 450, 450), in: columns) == 1)
        #expect(PageEditor.position(of: PageBox(550, 400, 950, 450), in: columns) == 3)
        #expect(PageEditor.position(of: PageBox(50, 10, 950, 50), in: columns) == 0)
    }
}
