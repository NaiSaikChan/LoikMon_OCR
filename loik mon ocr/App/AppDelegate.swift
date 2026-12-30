import AppKit

final class AppDelegate: NSObject, NSApplicationDelegate {
    weak var model: AppModel?

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool { true }

    /// The last corrections are saved a moment after typing: do not lose them.
    func applicationWillTerminate(_ notification: Notification) { model?.editing.saveAll() }

    func application(_ application: NSApplication, open urls: [URL]) {
        guard let model else { return }
        Task { await model.add(urls) }
    }
}
