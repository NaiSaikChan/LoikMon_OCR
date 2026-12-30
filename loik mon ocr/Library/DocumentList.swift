import MonCore
import SwiftUI

struct DocumentList: View {
    @Environment(AppModel.self) private var model
    @Environment(\.words) private var words

    var body: some View {
        @Bindable var model = model
        List(selection: $model.selection) {
            Section {
                ForEach(model.library.documents) { document in
                    DocumentRow(document: document).tag(document.id)
                }
            } header: {
                Text(words[.documents]).appFont(.caption).foregroundStyle(.secondary)
            }
        }
        .overlay {
            if model.library.isLoaded && model.library.documents.isEmpty {
                Text(words[.noDocuments]).foregroundStyle(.secondary).multilineTextAlignment(.center).padding(24)
            }
        }
        .safeAreaInset(edge: .bottom) {
            VStack(alignment: .leading, spacing: 10) {
                if model.models.available != nil || model.models.current == nil || model.models.work != nil { ModelNote() }
                HStack {
                    AddFilesButton(document: nil).buttonStyle(.borderedProminent)
                    Spacer()
                    SettingsLink { Label(words[.settings], systemImage: "gearshape") }.labelStyle(.iconOnly).buttonStyle(.borderless)
                    Button(words[.help], systemImage: "questionmark.circle") { model.isShowingHelp = true }.labelStyle(.iconOnly).buttonStyle(.borderless)
                }
            }
            .padding(12)
        }
        .toolbar {
            ToolbarItem {
                Button(words[.home], systemImage: "house") { model.selection = nil }.disabled(model.selection == nil).hint(words[.home])
            }
        }
    }
}
