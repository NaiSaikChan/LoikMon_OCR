import MonCore
import SwiftUI
import UniformTypeIdentifiers

/// The window: the documents on the left, and the open one or the start page beside them.
struct RootView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.words) private var words
    @State private var columns = NavigationSplitViewVisibility.automatic
    @State private var isDropping = false

    var body: some View {
        @Bindable var model = model
        NavigationSplitView(columnVisibility: $columns) {
            DocumentList().navigationSplitViewColumnWidth(min: 210, ideal: 250, max: 340)
        } detail: {
            if let document = model.document {
                DocumentView(document: document).id(document.id)
            } else {
                StartView()
            }
        }
        .dropDestination(for: URL.self) { urls, _ in
            Task { await model.add(urls) }
            return true
        } isTargeted: {
            isDropping = $0
        }
        .overlay {
            if isDropping { DropHint() }
        }
        .onAppear { hideDocuments() }  // macOS remembers a hidden list, but the start page needs it
        .onChange(of: model.step) { hideDocuments() }
        .onChange(of: model.selection) { hideDocuments() }
        .sheet(isPresented: $model.isShowingHelp) { HelpView() }
        .sheet(item: $model.alert) { DialogView(title: $0.title(words), message: $0.message(words)) }
        .sheet(isPresented: Binding(isPresent: Bindable(model.library).writeProblem)) {
            DialogView(title: words[.diskProblem], message: model.library.writeProblem ?? "")
        }
        .sheet(item: $model.toDelete) { document in
            DialogView(title: words[.deleteAsk, document.info.title], message: words[.deleteWhy], confirm: words[.delete]) { model.delete(document) }
        }
    }

    /// Comparing a page needs the whole width.
    private func hideDocuments() {
        withAnimation { columns = model.document != nil && model.step == .check ? .detailOnly : .all }
    }
}
