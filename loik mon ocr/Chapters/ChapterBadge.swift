import MonCore
import SwiftUI

/// Stands above a paragraph where a chapter begins.
struct ChapterBadge: View {
    let mark: ChapterMark
    @Environment(AppModel.self) private var model
    @Environment(\.words) private var words

    var body: some View {
        Button { model.panel = .chapters } label: {
            Label {
                HStack(spacing: 5) {
                    Text(words[.chapter]).appFont(.caption).fontWeight(.semibold)
                    if !mark.title.isEmpty { Text(mark.title).font(AppFont.font(.caption, .mon)).foregroundStyle(.secondary).lineLimit(1) }
                }
            } icon: {
                Image(systemName: "bookmark.fill").imageScale(.small)
            }
            .foregroundStyle(.tint)
        }
        .buttonStyle(.plain)
        .hint(words[.chapters])
    }
}
