import AppKit
import MonCore

/// An AppKit view, because it scrolls along when the mouse leaves the visible part, and gets Esc without a click before.
final class MarkingView: NSView {
    var onChange: (PageBox?) -> Void = { _ in }
    var onMarked: (PageBox) -> Void = { _ in }
    var onCancel: () -> Void = {}

    private static let least = 5.0  // points: less is a click
    private var start: CGPoint?

    override var isFlipped: Bool { true }
    override var acceptsFirstResponder: Bool { true }
    override var mouseDownCanMoveWindow: Bool { false }
    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }

    override func viewDidMoveToWindow() {
        super.viewDidMoveToWindow()
        Task { window?.makeFirstResponder(self) }
    }

    override func resetCursorRects() { addCursorRect(visibleRect, cursor: .crosshair) }

    override func mouseDown(with event: NSEvent) {
        window?.makeFirstResponder(self)
        start = place(of: event)
    }

    override func mouseDragged(with event: NSEvent) {
        guard start != nil else { return }
        autoscroll(with: event)
        onChange(box(to: place(of: event)))
    }

    override func mouseUp(with event: NSEvent) {
        guard start != nil else { return }
        let box = box(to: place(of: event))
        start = nil
        onChange(nil)
        if let box { onMarked(box) }
    }

    override func cancelOperation(_ sender: Any?) {
        start = nil
        onChange(nil)
        onCancel()
    }

    private func place(of event: NSEvent) -> CGPoint { convert(event.locationInWindow, from: nil) }

    private func box(to end: CGPoint) -> PageBox? {
        guard let start, bounds.width > 0, bounds.height > 0, abs(end.x - start.x) >= Self.least, abs(end.y - start.y) >= Self.least else { return nil }
        return PageBox(
            corner: (start.x / bounds.width, start.y / bounds.height), corner: (end.x / bounds.width, end.y / bounds.height))
    }
}
