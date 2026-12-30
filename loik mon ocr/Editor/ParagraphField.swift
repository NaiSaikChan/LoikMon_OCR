import MonCore
import SwiftUI

/// Shows a `ParagraphTextView`, which is as high as its text.
struct ParagraphField: NSViewRepresentable {
    let text: String
    let label: String
    let font: String
    let size: Double
    var isHeading = false
    var isEditable = true
    /// Where the cursor should go. A new value takes the keyboard.
    var cursor: PageEditor.Cursor?
    let onChange: (String) -> Void
    let onFocus: () -> Void
    /// Return, Backspace and the arrow keys at the edges. True when the key was used.
    var onKey: (ParagraphKey) -> Bool = { _ in false }

    func makeCoordinator() -> ParagraphCoordinator { ParagraphCoordinator() }

    func makeNSView(context: Context) -> ParagraphTextView {
        let view = ParagraphTextView.make()
        view.delegate = context.coordinator
        return view
    }

    func updateNSView(_ view: ParagraphTextView, context: Context) {
        let coordinator = context.coordinator
        (coordinator.onChange, coordinator.onKey) = (onChange, onKey)
        view.onFocus = onFocus
        view.isEditable = isEditable
        view.setAccessibilityLabel(label)
        let looksDifferent = view.fontFamily != font || view.fontSize != size || view.isHeading != isHeading
        (view.fontFamily, view.fontSize, view.isHeading) = (font, size, isHeading)
        // While a letter is being composed the text must stay as it is.
        if (looksDifferent || view.markup != text) && !view.hasMarkedText() {
            view.show(text)
            view.invalidateIntrinsicContentSize()
        }
        if let cursor, cursor != coordinator.lastCursor {
            coordinator.lastCursor = cursor
            Task {
                guard let window = view.window else { return }
                window.makeFirstResponder(view)
                let length = view.string.utf16.count, start = min(cursor.range.location, length)
                view.setSelectedRange(NSRange(location: start, length: min(cursor.range.length, length - start)))
                view.scrollRangeToVisible(view.selectedRange())
            }
        }
    }

    func sizeThatFits(_ proposal: ProposedViewSize, nsView: ParagraphTextView, context: Context) -> CGSize? {
        guard let width = proposal.width, width > 0, width.isFinite else { return nil }
        return CGSize(width: width, height: nsView.height(for: width))
    }
}
