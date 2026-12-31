import MonCore
import SwiftUI

/// One line of the table of contents.
struct ChapterRow: View {
    let chapter: Chapter
    let page: Int
    let isOpen: Bool
    let open: () -> Void
    let change: (_ title: String?, _ level: Int?) -> Void
    let remove: () -> Void
    @Environment(\.words) private var words
    @State private var isRenaming = false
    @State private var title = ""
    @FocusState private var isTyping: Bool

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 8) {
            if isRenaming {
                TextField(words[.chapter], text: $title, axis: .vertical)
                    .font(AppFont.font(.body, .mon))
                    .textFieldStyle(.roundedBorder)
                    .focused($isTyping)
                    .onSubmit(save)
                    .onExitCommand { isRenaming = false }
                    .onChange(of: isTyping) { _, isTyping in if !isTyping, isRenaming { save() } }
            } else {
                Button(action: open) {
                    HStack(alignment: .firstTextBaseline, spacing: 8) {
                        Text(chapter.title)
                            .font(AppFont.font(.body, .mon))
                            .fontWeight(chapter.level == 1 ? .medium : .regular)
                            .foregroundStyle(isOpen ? AnyShapeStyle(.tint) : AnyShapeStyle(.primary))
                            .lineLimit(6)  // a whole paragraph can be marked too
                            .frame(maxWidth: .infinity, alignment: .leading)
                        Text(words.digits(page)).appFont(.caption).foregroundStyle(.secondary)
                    }
                    .contentShape(.rect)
                }
                .buttonStyle(.plain)
                .accessibilityLabel("\(chapter.title), \(words[.page, page])")
                menu
            }
        }
        .padding(.leading, Double(chapter.level - 1) * 18)
        .padding(.vertical, 3)
    }

    private var menu: some View {
        Menu(chapter.title, systemImage: "ellipsis") {
            Button(words[.rename], systemImage: "pencil", action: rename)
            Divider()
            Button(words[.chapterInside], systemImage: "increase.indent") { change(nil, chapter.level + 1) }.disabled(chapter.level == ChapterMark.levels.upperBound)
            Button(words[.chapterOutside], systemImage: "decrease.indent") { change(nil, chapter.level - 1) }.disabled(chapter.level == ChapterMark.levels.lowerBound)
            Divider()
            Button(words[.chapterRemove], systemImage: "bookmark.slash", role: .destructive, action: remove)
        }
        .labelStyle(.iconOnly)
        .menuStyle(.button)
        .buttonStyle(.borderless)
        .menuIndicator(.hidden)
        .fixedSize()
    }

    private func rename() {
        (title, isRenaming, isTyping) = (chapter.title, true, true)
    }

    private func save() {
        isRenaming = false
        if title.trimmed != chapter.title { change(title, nil) }
    }
}
