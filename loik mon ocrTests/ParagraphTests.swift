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
}
