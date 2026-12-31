import MonCore
import SwiftUI

/// The chapters of a book, which become the table of contents of the exported file.
struct ChaptersView: View {
    let document: BookDocument
    let navigator: PageNavigator?
    @Environment(AppModel.self) private var model
    @Environment(\.words) private var words
    @State private var isLooking = false
    @State private var foundNone = false

    private var missing: [String] { document.info.chapterSearch?.missing ?? [] }

    var body: some View {
        let chapters = document.chapters
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text(words[.chapters]).appFont(.headline).fontWeight(.semibold)
                Spacer()
                ChaptersMenu(isEmpty: chapters.isEmpty, removeAll: removeAll)
                Button(words[.close], systemImage: "xmark") { model.panel = nil }.labelStyle(.iconOnly).buttonStyle(.borderless)
            }
            Text(words[chapters.isEmpty ? .chaptersEmpty : .chaptersHint]).appFont(.callout).foregroundStyle(.secondary)
            Button(words[.chaptersFind], systemImage: "list.bullet.rectangle", action: find)
                .disabled(isLooking || document.readCount == 0)
            ChaptersNote(isLooking: isLooking, foundNone: foundNone, count: chapters.count, undo: model.library.canUndoChapters(in: document) ? { undo() } : nil)
            List {
                ForEach(chapters) { chapter in
                    ChapterRow(chapter: chapter, page: document.number(of: chapter.id.key), isOpen: chapter.id.key == navigator?.key, open: { open(chapter) }) { title, level in
                        change { model.library.setChapter(chapter.id, title: title, level: level, in: document) }
                    } remove: {
                        change { model.library.removeChapter(chapter.id, from: document) }
                    }
                }
                if !missing.isEmpty {
                    Section {
                        ForEach(missing.indices, id: \.self) { i in MissingChapterRow(title: missing[i]) { put(missing[i]) } }
                    } header: {
                        MissingChaptersHeader(count: missing.count)
                    }
                }
            }
            .listStyle(.plain)
            .scrollContentBackground(.hidden)
        }
        .padding(14)
        .onExitCommand { model.panel = nil }
    }

    /// The text on the screen is saved first, and the open page shows the change at once.
    private func change(_ action: () -> Void) {
        model.editing.saveAll()
        action()
        model.editing.pagesChanged(of: document)
        foundNone = false
    }

    private func find() {
        model.editing.saveAll()
        isLooking = true
        Task {
            let isFound = await model.library.findChapters(in: document)
            model.editing.pagesChanged(of: document)
            (isLooking, foundNone) = (false, !isFound)
        }
    }

    private func removeAll() { change { model.library.removeAllChapters(from: document) } }
    private func undo() { change { model.library.undoChapters(in: document) } }

    private func open(_ chapter: Chapter) {
        navigator?.go(to: chapter.id.key)
        guard let editor = navigator?.editor, editor.blocks.indices.contains(chapter.id.block) else { return }
        editor.selection = editor.blocks[chapter.id.block].id
    }

    /// At the paragraph that the user selected, else at the top of the open page.
    private func put(_ title: String) {
        guard let navigator, let key = navigator.key else { return }
        change { model.library.addChapter(title, on: key, block: navigator.editor.flatMap { $0.index(of: $0.selection) }, in: document) }
    }
}
