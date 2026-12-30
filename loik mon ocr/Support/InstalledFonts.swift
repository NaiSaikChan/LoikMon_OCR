import AppKit
import Observation

/// The fonts on this Mac, the ones with Mon letters first. The list follows when a font is installed while the app runs.
@Observable
final class InstalledFonts {
    private(set) var withMon: [String] = []
    private(set) var others: [String] = []

    /// Runs as long as the window is open.
    func watch() async {
        await look()
        for await _ in NotificationCenter.default.notifications(named: NSFont.fontSetChangedNotification).map({ _ in () }) { await look() }
    }

    private func look() async {
        let names = NSFontManager.shared.availableFontFamilies.filter { !$0.hasPrefix(".") && MonFont(family: $0).bundled == nil }
        withMon = await Self.findMon(in: names)
        let found = Set(withMon)
        others = names.filter { !found.contains($0) }
    }

    /// Opening every font takes a moment.
    @concurrent private nonisolated static func findMon(in names: [String]) async -> [String] { names.filter { MonFont(family: $0).hasMon } }
}
