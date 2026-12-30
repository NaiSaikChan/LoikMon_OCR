import AppKit
import MonCore
import SwiftUI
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

    @Test("The text stays in its place when the space gets narrower")
    func narrower() throws {
        let field = ParagraphField(text: String(repeating: "လိက်မန် ", count: 60), label: "", font: BundledFont.pyidaungsu.family, size: 18, onChange: { _ in }, onFocus: {})
        let host = NSHostingView(rootView: VStack(spacing: 0) { field; Spacer(minLength: 0) })
        let window = NSWindow(contentRect: CGRect(x: 0, y: 0, width: 700, height: 900), styleMask: .borderless, backing: .buffered, defer: false)
        window.contentView = host
        for width in [700.0, 300, 500] {
            window.setContentSize(CGSize(width: width, height: 900))
            host.layoutSubtreeIfNeeded()
            let view = try #require(Self.textView(in: host))
            let place = view.convert(view.bounds, to: host)
            #expect(abs(place.minY) < 1 && place.width == width && place.height == view.height(for: width))
        }
    }

    private static func textView(in view: NSView) -> ParagraphTextView? {
        (view as? ParagraphTextView) ?? view.subviews.lazy.compactMap { textView(in: $0) }.first
    }
}
