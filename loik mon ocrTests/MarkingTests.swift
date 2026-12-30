import AppKit
import MonCore
import SwiftUI
import Testing
@testable import loik_mon_ocr

@MainActor @Suite("Marking a part of the page")
struct MarkingTests {
    /// What the mouse does, sent through a real window as macOS does it.
    private func drag(_ from: CGPoint, _ to: CGPoint, in window: NSWindow) throws {
        func send(_ type: NSEvent.EventType, _ place: CGPoint) throws {
            let event = try #require(NSEvent.mouseEvent(
                with: type, location: place, modifierFlags: [], timestamp: ProcessInfo.processInfo.systemUptime, windowNumber: window.windowNumber,
                context: nil, eventNumber: 0, clickCount: 1, pressure: type == .leftMouseUp ? 0 : 1))
            window.sendEvent(event)
        }
        try send(.leftMouseDown, from)
        for step in 1...4 {
            let share = Double(step) / 4
            try send(.leftMouseDragged, CGPoint(x: from.x + (to.x - from.x) * share, y: from.y + (to.y - from.y) * share))
        }
        try send(.leftMouseUp, to)
    }

    private final class Seen {
        var marked: [PageBox] = [], during: [PageBox?] = [], isCancelled = false
    }

    @Test("Dragging inside a scroll view marks the box under the mouse; a click does not")
    func dragging() async throws {
        let seen = Seen()
        // Like the page in the editor: 400 × 500 points in a window of the same size.
        let view = ScrollView([.horizontal, .vertical]) {
            Color.white.frame(width: 400, height: 500).overlay {
                MarkingArea(onChange: { seen.during.append($0) }, onMarked: { seen.marked.append($0) }, onCancel: { seen.isCancelled = true })
            }
        }
        .gesture(MagnifyGesture())
        let window = NSWindow(contentRect: CGRect(x: 0, y: 0, width: 400, height: 500), styleMask: [.borderless], backing: .buffered, defer: false)
        window.isReleasedWhenClosed = false
        window.contentView = NSHostingView(rootView: view)
        window.orderFront(nil)
        defer { window.close() }
        window.contentView?.layoutSubtreeIfNeeded()
        try await Task.sleep(for: .milliseconds(200))

        try drag(CGPoint(x: 100, y: 450), CGPoint(x: 300, y: 250), in: window)  // from the top left, in the coordinates of the window
        let box = try #require(seen.marked.first)
        #expect(abs(box.x0 - 250) <= 3 && abs(box.y0 - 100) <= 3 && abs(box.x1 - 750) <= 3 && abs(box.y1 - 500) <= 3)
        #expect(seen.during.compactMap(\.self).count == 4 && seen.during.last == .some(nil))
        try drag(CGPoint(x: 100, y: 450), CGPoint(x: 101, y: 449), in: window)
        #expect(seen.marked.count == 1)
        window.firstResponder?.tryToPerform(#selector(NSResponder.cancelOperation), with: nil)
        #expect(seen.isCancelled)
    }

    @Test("A chosen color survives the way to the screen and back")
    func color() throws {
        for color in ThemeColor.choices { #expect(ThemeColor(Color(color))?.hex == color.hex) }
    }
}
