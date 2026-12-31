import MonCore
import SwiftUI

/// What the menus can do with the page in front.
struct PageActions {
    let editor: PageEditor?
    let navigator: PageNavigator

    var canUndo: Bool { editor?.canUndo ?? false }
    var canRedo: Bool { editor?.canRedo ?? false }
    func undo() { editor?.undo() }
    func redo() { editor?.redo() }
    func markChecked() { navigator.toggleChecked() }
    func step(by step: Int) { navigator.step(by: step) }
    func toggleDrawing() { navigator.isDrawing.toggle() }
    func removeBlock() { editor?.removeSelection() }
    func toggleChapter() { editor?.toggleChapterAtSelection() }
    func togglePicture() { navigator.isAddingPicture.toggle() }
}

extension FocusedValues {
    @Entry var pageActions: PageActions?
}
