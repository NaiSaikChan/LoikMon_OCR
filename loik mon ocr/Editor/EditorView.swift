import MonCore
import SwiftUI

/// Compares the picture of a page with its text.
struct EditorView: View {
    let document: BookDocument
    @Environment(AppModel.self) private var model
    @State private var navigator: PageNavigator?

    var body: some View {
        VStack(spacing: 0) {
            ReadingBanner(document: document)
            if let navigator, let key = navigator.key, let editor = navigator.editor {
                HStack(spacing: 0) {
                    PageRail(navigator: navigator)
                    Divider()
                    HSplitView {
                        SheetPane(navigator: navigator, editor: editor)
                            .frame(minWidth: 280, idealWidth: 560, maxWidth: .infinity, maxHeight: .infinity)
                        TextPane(navigator: navigator, editor: editor)
                            .frame(minWidth: 320, idealWidth: 560, maxWidth: .infinity, maxHeight: .infinity)
                    }
                }
                .onChange(of: document.pages[key]) { editor.pageChanged() }
                .focusedSceneValue(\.pageActions, PageActions(editor: editor, navigator: navigator))
                Divider()
                CheckBar(navigator: navigator, editor: editor)
            } else {
                NoPagesView()
            }
        }
        .onAppear(perform: open)
        .onDisappear { model.editing.saveAll() }
        .onChange(of: document.keys) { navigator?.keysChanged() }
        .task(id: document.info.state) { await findChapters() }
        .modifier(SideInspector(document: document, navigator: navigator))
    }

    /// For books that were read before the app knew chapters, and for the page that was open while the last one was read.
    private func findChapters() async {
        await model.library.findChaptersOnce(in: document)
        model.editing.pagesChanged(of: document)
    }

    private func open() {
        if navigator == nil { navigator = model.navigator(for: document) }
        navigator?.keysChanged()
    }
}
