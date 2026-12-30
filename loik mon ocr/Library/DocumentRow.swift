import MonCore
import SwiftUI

struct DocumentRow: View {
    let document: BookDocument
    @Environment(AppModel.self) private var model
    @Environment(\.words) private var words
    @State private var isRenaming = false
    @State private var name = ""

    var body: some View {
        HStack(spacing: 10) {
            if let file = document.info.files.first {
                PageThumbnail(what: document.keys.first.flatMap(document.picture) ?? document.picture(of: 1, in: file))
                    .frame(width: 32, height: 42)
                    .clipShape(.rect(cornerRadius: 3))
                    .overlay { RoundedRectangle(cornerRadius: 3).strokeBorder(.separator) }
            }
            VStack(alignment: .leading, spacing: 3) {
                Text(document.info.title).font(AppFont.font(.body, .mon)).lineLimit(1)
                Text(state).appFont(.caption).foregroundStyle(.secondary).lineLimit(1)
                if document.info.state == .queued {
                    ProgressView(value: Double(document.readCount), total: Double(max(1, document.keys.count))).controlSize(.mini).accessibilityHidden(true)
                }
            }
        }
        .padding(.vertical, 4)
        .contextMenu {
            Button(words[.rename] + "…", systemImage: "pencil", action: rename)
            Divider()
            Button(words[.delete] + "…", systemImage: "trash", role: .destructive) { model.toDelete = document }
        }
        .alert(words[.rename], isPresented: $isRenaming) {
            TextField(words[.documentName], text: $name)
            Button(words[.save]) { model.library.rename(document, to: name) }
            Button(words[.cancel], role: .cancel) {}
        }
    }

    private func rename() {
        name = document.info.title
        isRenaming = true
    }

    private var state: String {
        let ready = document.readCount, all = document.keys.count
        return switch document.info.state {
        case .new: words[.stateNew]
        case .queued: model.reading.documentID == document.id ? words[.stateReading, ready, all] : words[.stateWaiting]
        case .paused: words[.statePaused, ready, all]
        case .failed: words[.stateFailed]
        case .done: document.checkedCount == all ? words[.allCheckedState] : words[.stateCheck, document.checkedCount, all]
        }
    }
}
