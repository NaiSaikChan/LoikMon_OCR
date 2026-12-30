import MonCore

/// Keeps the editors of the pages that were open, with their undo steps and the blocks that are still being read.
final class EditingSession {
    private var editors: [BookDocument.ID: [PageKey: PageEditor]] = [:]
    private let library: Library
    private let reading: ReadingService

    init(library: Library, reading: ReadingService) { (self.library, self.reading) = (library, reading) }

    func editor(for key: PageKey, of document: BookDocument) -> PageEditor {
        if let editor = editors[document.id]?[key] { return editor }
        let editor = PageEditor(key, of: document, library: library, reading: reading)
        editors[document.id, default: [:]][key] = editor
        return editor
    }

    /// The text changed without the editors, such as by replacing a word on all pages.
    func pagesChanged(of document: BookDocument) {
        for editor in (editors[document.id] ?? [:]).values { editor.pageChanged() }
    }

    func saveAll() {
        for editor in editors.values.flatMap(\.values) { editor.saveNow() }
    }

    func forget(_ document: BookDocument) { editors[document.id] = nil }
}
