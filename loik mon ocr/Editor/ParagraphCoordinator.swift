import AppKit
import MonCore

final class ParagraphCoordinator: NSObject, NSTextViewDelegate {
    var onChange: (String) -> Void = { _ in }
    var onKey: (ParagraphKey) -> Bool = { _ in false }
    var lastCursor: PageEditor.Cursor?

    func textDidChange(_ notification: Notification) {
        guard let view = notification.object as? ParagraphTextView, !view.hasMarkedText() else { return }
        onChange(view.readMarkup())
        view.invalidateIntrinsicContentSize()
    }

    func textView(_ textView: NSTextView, doCommandBy selector: Selector) -> Bool {
        guard let view = textView as? ParagraphTextView, view.isEditable, !view.hasMarkedText() else { return false }
        let selection = view.selectedRange()
        switch selector {
        case #selector(NSResponder.insertNewline):
            if selection.length == 0, onKey(.newLine(at: selection.location)) { return true }
            return false
        case #selector(NSResponder.deleteBackward), #selector(NSResponder.deleteWordBackward):
            return selection == NSRange(location: 0, length: 0) && onKey(.backspaceAtStart)
        case #selector(NSResponder.moveUp):
            return selection.length == 0 && view.isOnEdge(top: true) && onKey(.up)
        case #selector(NSResponder.moveDown):
            return selection.length == 0 && view.isOnEdge(top: false) && onKey(.down)
        case #selector(NSResponder.insertTab), #selector(NSResponder.insertBacktab):
            return onKey(.tab(isBack: selector == #selector(NSResponder.insertBacktab)))
        default:
            return false
        }
    }
}
