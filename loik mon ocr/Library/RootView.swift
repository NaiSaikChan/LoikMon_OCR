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
        .onChange(of: model.step) { hideDocuments() }
        .onChange(of: model.selection) { hideDocuments() }
        .sheet(isPresented: $model.isShowingHelp) { HelpView() }
        .alert(model.alert?.title(words) ?? "", isPresented: Binding(isPresent: $model.alert)) {
            Button(words[.close]) {}
        } message: {
            Text(model.alert?.message(words) ?? "")
        }
        .alert(words[.diskProblem], isPresented: Binding(isPresent: Bindable(model.library).writeProblem)) {
            Button(words[.close]) {}
        } message: {
            Text(model.library.writeProblem ?? "")
        }
        .confirmationDialog(words[.deleteAsk, model.toDelete?.info.title ?? ""], isPresented: Binding(isPresent: $model.toDelete), presenting: model.toDelete) { document in
            Button(words[.delete], role: .destructive) { model.delete(document) }
            Button(words[.cancel], role: .cancel) {}
        } message: { _ in
            Text(words[.deleteWhy])
        }
    }

    /// Comparing a page needs the whole width.
    private func hideDocuments() {
        withAnimation { columns = model.document != nil && model.step == .check ? .detailOnly : .automatic }
    }
}
