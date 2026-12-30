import MonCore
import SwiftUI
import UniformTypeIdentifiers

/// Asks for PDF files and pictures. Without a document they start a new one.
struct AddFilesButton: View {
    let document: BookDocument?
    var title = Word.stepAdd
    @Environment(AppModel.self) private var model
    @Environment(\.words) private var words

    var body: some View {
        Button(words[title], systemImage: "plus", action: choose).help(words[.kinds])
    }

    private func choose() {
        let panel = NSOpenPanel()
        panel.allowedContentTypes = [.pdf, .image]
        panel.allowsMultipleSelection = true
        panel.message = words[.kinds]
        panel.prompt = words[.open]
        guard panel.runModal() == .OK else { return }
        let urls = panel.urls
        Task { await model.add(urls, to: document) }
    }
}
