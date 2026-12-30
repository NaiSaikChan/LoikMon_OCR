import AppKit
import MonCore
import Testing
@testable import loik_mon_ocr

@MainActor @Suite("Text of a paragraph")
struct ParagraphTests {
    @Test("Marks survive the text view")
    func marks() {
        AppFont.register()
        let view = ParagraphTextView.make()
        let text = "လိက် <b>မန်</b> <i>one</i> <b><i>two</i></b>\nend"
        view.show(text)
        #expect(view.string == "လိက် မန် one two\nend")
        #expect(view.readMarkup() == text)
    }

    @Test("Bold is put on and taken away")
    func bold() {
        let view = ParagraphTextView.make()
        view.show("one two")
        view.setSelectedRange(NSRange(location: 4, length: 3))
        view.toggleBold(nil)
        #expect(view.readMarkup() == "one <b>two</b>")
        view.toggleBold(nil)
        #expect(view.readMarkup() == "one two")
    }

    @Test("Longer text needs more height")
    func height() {
        let view = ParagraphTextView.make()
        view.show("one")
        let one = view.height(for: 300)
        view.show(String(repeating: "လိက်မန် ", count: 60))
        #expect(view.height(for: 300) > 3 * one)
    }

    @Test("Asking for the height in another width leaves the lines as they are")
    func measuring() throws {
        let view = ParagraphTextView.make()
        view.show(String(repeating: "လိက်မန် ", count: 60))
        let high = view.height(for: 500)
        view.setFrameSize(CGSize(width: 500, height: high))
        #expect(view.height(for: 200) > high)
        let container = try #require(view.textContainer), layout = try #require(view.layoutManager)
        layout.ensureLayout(for: container)
        #expect(container.size.width == 500 && layout.usedRect(for: container).height <= high)
    }
}
