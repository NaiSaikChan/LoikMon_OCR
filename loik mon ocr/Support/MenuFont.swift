import AppKit
import MonCore
import SwiftUI

/// Menus belong to macOS and have the system's font. This gives them the font of the app's language.
final class MenuFont: NSObject {
    private var font: NSFont?

    override init() {
        super.init()
        // Menus are made anew all the time: each gets its font when it is about to open.
        NotificationCenter.default.addObserver(self, selector: #selector(menuOpens), name: NSMenu.didBeginTrackingNotification, object: nil)
    }

    func use(_ language: AppLanguage) {
        font = language == .english ? nil : NSFont(name: AppFont.family, size: AppFont.size(.body))
        apply(to: NSApp.mainMenu)
    }

    @objc private func menuOpens(_ notification: Notification) { apply(to: notification.object as? NSMenu) }

    private func apply(to menu: NSMenu?) {
        guard let menu else { return }
        menu.font = font
        for item in menu.items { apply(to: item.submenu) }
    }
}
