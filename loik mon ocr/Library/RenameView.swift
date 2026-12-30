import MonCore
import SwiftUI

struct RenameView: View {
    let document: BookDocument
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    @Environment(\.words) private var words
    @State private var name = ""

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text(words[.documentName]).appFont(.title3).bold()
            TextField(words[.documentName], text: $name)
                .textFieldStyle(.roundedBorder)
                .font(AppFont.font(.body, .mon))
                .onSubmit(save)
            HStack {
                Spacer()
                Button(words[.cancel], role: .cancel) { dismiss() }.keyboardShortcut(.cancelAction)
                Button(words[.save], action: save).keyboardShortcut(.defaultAction).disabled(name.trimmed.isEmpty)
            }
            .controlSize(.large)
        }
        .padding(22)
        .frame(width: 420)
        .onAppear { name = document.info.title }
    }

    private func save() {
        model.library.rename(document, to: name)
        dismiss()
    }
}
