import MonCore
import SwiftUI

/// Reads one page again, turned or with its header.
struct ReadAgainView: View {
    let document: BookDocument
    let key: PageKey
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    @Environment(\.words) private var words
    @State private var turn = 0
    @State private var cutsMargins = true

    private var file: SourceFile? { document.file(key.file) }

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text(words[.againAsk]).appFont(.title2).bold()
            Text(words[.againWhy]).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
            if let file {
                PageThumbnail(what: PagePicture(url: document.url(of: file), kind: file.kind, page: key.page, turn: turn))
                    .frame(height: 260)
                    .frame(maxWidth: .infinity)
                    .padding(12)
                    .background(.ground, in: .rect(cornerRadius: 10))
            }
            Picker(words[.againTurn], selection: $turn) {
                ForEach([0, 90, 180, 270], id: \.self) { Text(words[.degrees, $0]).tag($0) }
            }
            if file?.kind == .pdf {
                Toggle(words[.cutMargins], isOn: $cutsMargins)
            }
            HStack {
                Spacer()
                Button(words[.cancel], role: .cancel) { dismiss() }.keyboardShortcut(.cancelAction)
                Button(words[.againGo], systemImage: "arrow.clockwise", action: read).keyboardShortcut(.defaultAction)
            }
        }
        .padding(22)
        .frame(width: 460)
        .onAppear {
            turn = document.view(of: key).turn
            cutsMargins = document.info.cutsMargins
        }
    }

    private func read() {
        model.editing.editor(for: key, of: document).saveNow()
        model.reading.readAgain(key, turn: turn, cutsMargins: cutsMargins, of: document)
        dismiss()
    }
}
