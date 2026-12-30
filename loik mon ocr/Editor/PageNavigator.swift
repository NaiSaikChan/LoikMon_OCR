import MonCore
import Observation

/// Which page of a document is open, and how it is shown.
@Observable
final class PageNavigator {
    let document: BookDocument
    private let library: Library
    private let session: EditingSession

    private(set) var key: PageKey?
    /// Set while the user marks something on the page.
    var tool: MarkingTool?
    var showsBlocks = true
    /// 1 is as wide as the space.
    var zoom = 1.0

    static let zooms = 0.4...4.0

    init(_ document: BookDocument, library: Library, session: EditingSession) {
        (self.document, self.library, self.session) = (document, library, session)
        key = document.keys.first { document.pages[$0]?.isChecked != true } ?? document.keys.first
    }

    var index: Int? { document.keys.firstIndex { $0 == key } }
    var isFirst: Bool { index == 0 }
    var isLast: Bool { index == document.keys.count - 1 }
    var editor: PageEditor? { key.map { session.editor(for: $0, of: document) } }
    var canCheck: Bool { key.flatMap { document.pages[$0] }.map { $0.again == nil && $0.status != .failed } ?? false }

    var isDrawing: Bool {
        get { tool == .text }
        set { tool = newValue ? .text : nil }
    }
    var isAddingPicture: Bool {
        get { tool == .picture }
        set { tool = newValue ? .picture : nil }
    }

    func go(to new: PageKey) {
        guard new != key, document.keys.contains(new) else { return }
        editor?.saveNow()
        key = new
        tool = nil
    }

    func step(by step: Int) {
        guard let index, document.keys.indices.contains(index + step) else { return }
        go(to: document.keys[index + step])
    }

    /// The pages of the document changed.
    func keysChanged() {
        if key.map(document.keys.contains) != true { key = document.keys.first }
    }

    /// Marks the page as correct and opens the next one that is not, or takes the mark away.
    func toggleChecked() {
        guard let key, canCheck else { return }
        editor?.saveNow()
        let isChecked = document.pages[key]?.isChecked ?? false
        library.setChecked(!isChecked, key, of: document)
        guard !isChecked, let index else { return }
        let others = document.keys[(index + 1)...] + document.keys[..<index]
        if let next = others.first(where: { document.pages[$0]?.isChecked != true }) { go(to: next) }
    }

    func zoom(by factor: Double) { zoom = min(Self.zooms.upperBound, max(Self.zooms.lowerBound, zoom * factor)) }
}
