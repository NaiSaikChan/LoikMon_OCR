import MonCore
import SwiftUI

/// The menus of the app.
struct AppCommands: Commands {
    let model: AppModel
    @FocusedValue(\.pageActions) private var page

    private var words: Words { Words(model.language) }
    private var hasDocument: Bool { model.document != nil }

    var body: some Commands {
        CommandGroup(replacing: .newItem) {
            AddFilesButton(document: nil)
                .environment(model)
                .appLanguage(model.language)
                .keyboardShortcut("o")
        }
        CommandGroup(replacing: .saveItem) {
            Button(words[.exportButton] + "…", systemImage: "square.and.arrow.up") { model.isExporting = true }
                .keyboardShortcut("e")
                .disabled(!hasDocument || model.document?.readCount == 0)
        }
        CommandGroup(replacing: .undoRedo) {
            Button(words[.undo], systemImage: "arrow.uturn.backward", action: undo).keyboardShortcut("z")
            Button(words[.redo], systemImage: "arrow.uturn.forward", action: redo).keyboardShortcut("z", modifiers: [.command, .shift])
        }
        CommandGroup(replacing: .textEditing) {
            Button(words[.findButton] + "…", systemImage: "magnifyingglass") { model.panel = .find }
                .keyboardShortcut("f")
                .disabled(!hasDocument || model.step != .check)
        }
        CommandGroup(replacing: .textFormatting) {
            Button(words[.bold], systemImage: "bold") { ParagraphTextView.send(#selector(ParagraphTextView.toggleBold)) }.keyboardShortcut("b")
            Button(words[.italic], systemImage: "italic") { ParagraphTextView.send(#selector(ParagraphTextView.toggleItalic)) }.keyboardShortcut("i")
            Divider()
            Button(words[.largerText], systemImage: "textformat.size.larger") { changeSize(by: 2) }.keyboardShortcut("+")
            Button(words[.smallerText], systemImage: "textformat.size.smaller") { changeSize(by: -2) }.keyboardShortcut("-")
        }
        CommandMenu(words[.pageList]) {
            Button(words[.markDone], systemImage: "checkmark.circle") { page?.markChecked() }
                .keyboardShortcut(.return)
            Button(words[.previousPage], systemImage: "chevron.up") { page?.step(by: -1) }
                .keyboardShortcut(.upArrow, modifiers: [.command, .option])
            Button(words[.nextPage], systemImage: "chevron.down") { page?.step(by: 1) }
                .keyboardShortcut(.downArrow, modifiers: [.command, .option])
            Divider()
            Button(words[.drawBlock], systemImage: "rectangle.dashed") { page?.toggleDrawing() }
                .keyboardShortcut("d")
            Button(words[.addPicture], systemImage: "photo.badge.plus") { page?.togglePicture() }
                .keyboardShortcut("d", modifiers: [.command, .shift])
                .disabled(page?.editor?.isEditable != true)
            Button(words[.removeBlock], systemImage: "trash") { page?.removeBlock() }
                .keyboardShortcut(.delete, modifiers: [.command, .shift])
                .disabled(page?.editor?.canRemoveSelection != true)
            Divider()
            Button(words[.chapterHere], systemImage: "bookmark") { page?.toggleChapter() }
                .keyboardShortcut("k")
                .disabled(page?.editor?.canMarkChapter != true)
            Button(words[.chapters], systemImage: "list.bullet.indent") { model.panel = model.panel == .chapters ? nil : .chapters }
                .keyboardShortcut("k", modifiers: [.command, .shift])
                .disabled(!hasDocument || model.step != .check)
        }
        CommandGroup(replacing: .help) {
            Button(words[.help], systemImage: "questionmark.circle") { model.isShowingHelp = true }
                .keyboardShortcut("?")
        }
    }

    private func changeSize(by step: Double) {
        model.textSize = min(AppModel.textSizes.upperBound, max(AppModel.textSizes.lowerBound, model.textSize + step))
    }

    /// Fields such as the name of a document undo their own typing; everything else is undone in the page.
    private func undo() {
        if page?.canUndo == true, !Self.isTypingInField { page?.undo() } else { NSApp.sendAction(Selector(("undo:")), to: nil, from: nil) }
    }

    private func redo() {
        if page?.canRedo == true, !Self.isTypingInField { page?.redo() } else { NSApp.sendAction(Selector(("redo:")), to: nil, from: nil) }
    }

    private static var isTypingInField: Bool { (NSApp.keyWindow?.firstResponder as? NSTextView)?.isFieldEditor ?? false }
}
