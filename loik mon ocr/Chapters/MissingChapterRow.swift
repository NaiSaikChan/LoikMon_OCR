import MonCore
import SwiftUI

/// A title in the printed table of contents that was not found in the text.
struct MissingChapterRow: View {
    let title: String
    let put: () -> Void
    @Environment(\.words) private var words

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 8) {
            Text(title).font(AppFont.font(.body, .mon)).foregroundStyle(.secondary).lineLimit(6).frame(maxWidth: .infinity, alignment: .leading)
            Button(words[.chapterPut], action: put).controlSize(.small)
        }
        .padding(.vertical, 3)
    }
}
