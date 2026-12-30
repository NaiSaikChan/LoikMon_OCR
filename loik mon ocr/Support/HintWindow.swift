import AppKit
import MonCore
import SwiftUI

/// The short explanation next to the pointer. The tooltips of macOS always use the system's font.
final class HintWindow {
    static let shared = HintWindow()

    private let panel: NSPanel = {
        let panel = NSPanel(contentRect: .zero, styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: true)
        panel.isOpaque = false
        panel.backgroundColor = .clear
        panel.hasShadow = true
        panel.level = .floating
        panel.ignoresMouseEvents = true
        panel.animationBehavior = .none
        return panel
    }()
    private var owner: UUID?
    private var lastUse = Date.distantPast

    private init() {
        // Who clicks or types does not need the explanation any more.
        NSEvent.addLocalMonitorForEvents(matching: [.leftMouseDown, .rightMouseDown, .keyDown, .scrollWheel]) { [weak self] event in
            self?.used()
            return event
        }
    }

    private func used() {
        lastUse = .now
        if let owner { hide(owner) }
    }

    /// `since`: when the pointer came to rest.
    func show(_ text: String, _ language: AppLanguage, for owner: UUID, since start: Date) {
        guard lastUse < start else { return }
        let view = NSHostingView(rootView: HintBubble(text: text).appLanguage(language))
        let size = view.fittingSize, pointer = NSEvent.mouseLocation
        let screen = NSScreen.screens.first { $0.frame.contains(pointer) }?.visibleFrame ?? .zero
        var origin = CGPoint(x: pointer.x + 8, y: pointer.y - size.height - 18)
        origin.x = max(screen.minX + 4, min(origin.x, screen.maxX - size.width - 4))
        if origin.y < screen.minY { origin.y = pointer.y + 14 }
        panel.contentView = view
        panel.setFrame(CGRect(origin: origin, size: size), display: true)
        panel.orderFront(nil)
        self.owner = owner
    }

    /// Only the one that is shown can take itself away.
    func hide(_ owner: UUID) {
        guard self.owner == owner else { return }
        panel.orderOut(nil)
        self.owner = nil
    }
}
