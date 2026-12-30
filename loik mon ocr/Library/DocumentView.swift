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
        .navigationTitle(document.info.title)
        .toolbar {
            ToolbarItem(placement: .principal) {
                Picker(words[.stepPages], selection: $model.step) {
                    Label(words[.stepPages], systemImage: "square.grid.2x2").tag(AppModel.Step.pages)
                    Label(words[.stepCheck], systemImage: "text.viewfinder").tag(AppModel.Step.check)
                }
                .pickerStyle(.segmented)
                .labelStyle(.titleAndIcon)
                .labelsHidden()
            }
            ToolbarItem(placement: .primaryAction) {
                Button(words[.exportButton], systemImage: "square.and.arrow.up") { model.isExporting = true }
                    .labelStyle(.titleAndIcon)
                    .disabled(document.readCount == 0)
            }
        }
        .sheet(isPresented: $model.isExporting) { ExportView(document: document) }
        .onChange(of: model.step) { _, step in if step == .pages { model.isFinding = false } }
    }
}
