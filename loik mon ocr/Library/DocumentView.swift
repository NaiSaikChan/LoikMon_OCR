import MonCore
import SwiftUI

/// One document, at the step where the user is.
struct DocumentView: View {
    let document: BookDocument
    @Environment(AppModel.self) private var model
    @Environment(\.words) private var words

    var body: some View {
        @Bindable var model = model
        Group {
            switch model.step {
            case .pages: ChoosePagesView(document: document)
            case .check: EditorView(document: document)
            }
        }
        .navigationTitle(document.info.title)  // for the list of windows
        .toolbar(removing: .title)
        .toolbar {
            ToolbarItem(placement: .navigation) {
                Text(document.info.title).font(AppFont.font(.headline, .mon)).lineLimit(1).truncationMode(.middle).frame(maxWidth: 260).padding(.horizontal, 6)
            }
            ToolbarItem(placement: .principal) {
                ChoiceBar(
                    label: words[.stepPages],
                    choices: [
                        .init(id: AppModel.Step.pages, title: words[.stepPages], image: "square.grid.2x2"),
                        .init(id: .check, title: words[.stepCheck], image: "text.viewfinder"),
                    ], selection: $model.step)
                    .appLanguage(words.language)
            }
            ToolbarItem(placement: .primaryAction) {
                Button(words[.exportButton], systemImage: "square.and.arrow.up") { model.isExporting = true }
                    .labelStyle(.titleAndIcon)
                    .appLanguage(words.language)
                    .disabled(document.readCount == 0)
            }
        }
        .sheet(isPresented: $model.isExporting) { ExportView(document: document) }
        .onChange(of: model.step) { _, step in if step == .pages { model.isFinding = false } }
    }
}
