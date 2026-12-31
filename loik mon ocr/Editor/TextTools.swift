import MonCore
import SwiftUI

/// The buttons above the text.
struct TextTools: View {
    let navigator: PageNavigator
    let editor: PageEditor
    @Environment(AppModel.self) private var model
    @Environment(\.words) private var words
    @State private var isReadingAgain = false
    @State private var isRestoring = false

    var body: some View {
        HStack(spacing: 8) {
            ControlGroup {
                Button(words[.undo], systemImage: "arrow.uturn.backward", action: editor.undo).disabled(!editor.canUndo).hint(words[.undo])
                Button(words[.redo], systemImage: "arrow.uturn.forward", action: editor.redo).disabled(!editor.canRedo).hint(words[.redo])
            }
            .fixedSize()
            ControlGroup {
                Button(words[.bold], systemImage: "bold") { ParagraphTextView.send(#selector(ParagraphTextView.toggleBold)) }.hint(words[.bold])
                Button(words[.italic], systemImage: "italic") { ParagraphTextView.send(#selector(ParagraphTextView.toggleItalic)) }.hint(words[.italic])
            }
            .fixedSize()
            .disabled(!editor.isEditable)
            Spacer(minLength: 0)
            Button(words[.chapters], systemImage: "list.bullet.indent") { toggle(.chapters) }.hint(words[.chapters])
            Button(words[.findButton], systemImage: "magnifyingglass") { toggle(.find) }.hint(words[.findButton])
            Button(words[.copyText], systemImage: "doc.on.doc", action: copy).disabled(editor.plainText.isEmpty).hint(words[.copyText])
            Menu(words[.morePage], systemImage: "ellipsis.circle") {
                Button(words[.againButton] + "…", systemImage: "arrow.clockwise") { isReadingAgain = true }.disabled(editor.page == nil || editor.page?.again != nil)
                Button(words[.restore] + "…", systemImage: "clock.arrow.circlepath") { isRestoring = true }
                    .disabled(!editor.isEditable || !(editor.page?.isEdited ?? false))
            }
            .menuIndicator(.hidden)
            .fixedSize()
            .hint(words[.morePage])
        }
        .labelStyle(.iconOnly)
        .buttonStyle(.borderless)
        .padding(.horizontal, 12)
        .frame(height: 44)
        .sheet(isPresented: $isReadingAgain) { ReadAgainView(document: navigator.document, key: editor.key) }
        .sheet(isPresented: $isRestoring) {
            DialogView(title: words[.restoreAsk], message: words[.restoreWhy], confirm: words[.restoreGo], action: restore)
        }
    }

    private func toggle(_ panel: SidePanel) { model.panel = model.panel == panel ? nil : panel }

    private func copy() {
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(editor.plainText, forType: .string)
    }

    private func restore() {
        editor.saveNow()
        model.library.restore(editor.key, of: navigator.document)
    }
}
