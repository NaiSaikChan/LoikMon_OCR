import MonCore
import SwiftUI

/// Chooses the pages to read. A large book does not have to be read at once.
struct ChoosePagesView: View {
    let document: BookDocument
    @Environment(AppModel.self) private var model
    @Environment(\.words) private var words
    @State private var title = ""
    @State private var cutsMargins = true
    /// Files for which the user has not chosen a page yet.
    @State private var unfinished: Set<Int> = []

    private var isBusy: Bool { document.info.state == .queued }

    var body: some View {
        VStack(spacing: 0) {
            // A new document is started below, after choosing the pages.
            if document.info.state != .new { ReadingBanner(document: document) }
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    VStack(alignment: .leading, spacing: 6) {
                        Text(words[.setupTitle]).appFont(.title).bold()
                        Text(words[.pagesExplained]).foregroundStyle(.secondary)
                    }
                    if isBusy { Label(words[.busy], systemImage: "lock").appFont(.callout).foregroundStyle(.gold) }
                    settings
                    ForEach(document.info.files) { file in
                        FilePages(document: document, file: file, isUnfinished: isUnfinished(file))
                    }
                    AddFilesButton(document: document, title: .moreFiles).controlSize(.large)
                }
                .disabled(isBusy)
                .padding(26)
                .frame(maxWidth: 1080)
                .frame(maxWidth: .infinity)
            }
            Divider()
            StartBar(document: document, isReady: unfinished.isEmpty)
        }
        .background(.ground)
        .onAppear { (title, cutsMargins) = (document.info.title, document.info.cutsMargins) }
        .onDisappear { model.library.rename(document, to: title) }
    }

    private var settings: some View {
        VStack(alignment: .leading, spacing: 14) {
            LabeledContent(words[.documentName]) {
                TextField(words[.documentName], text: $title)
                    .labelsHidden()
                    .textFieldStyle(.roundedBorder)
                    .font(AppFont.font(.body, .mon))
                    .onSubmit { model.library.rename(document, to: title) }
            }
            if document.info.files.contains(where: { $0.kind == .pdf }) {
                Toggle(isOn: $cutsMargins) {
                    Text(words[.cutMargins])
                    Text(words[.cutMarginsHint]).appFont(.callout).foregroundStyle(.secondary)
                }
                .onChange(of: cutsMargins) { model.library.setCutsMargins(cutsMargins, of: document) }
            }
        }
        .padding(18)
        .background(.background, in: .rect(cornerRadius: 12))
    }

    private func isUnfinished(_ file: SourceFile) -> Binding<Bool> {
        Binding { unfinished.contains(file.id) } set: { if $0 { unfinished.insert(file.id) } else { unfinished.remove(file.id) } }
    }
}
