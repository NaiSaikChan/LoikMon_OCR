import MonCore
import SwiftUI

/// The buttons above the picture.
struct SheetTools: View {
    @Bindable var navigator: PageNavigator
    let editor: PageEditor
    @Environment(\.words) private var words
    @State private var isAskingToClear = false

    private var canDraw: Bool { editor.page?.again == nil }

    var body: some View {
        HStack(spacing: 8) {
            Toggle(words[.drawBlock], systemImage: "rectangle.dashed.badge.record", isOn: $navigator.isDrawing)
                .toggleStyle(.button)
                .disabled(!canDraw)
                .hint(words[.drawHint])
            Toggle(words[.addPicture], systemImage: "photo.badge.plus", isOn: $navigator.isAddingPicture)
                .toggleStyle(.button)
                .labelStyle(.iconOnly)
                .disabled(!editor.isEditable)
                .hint(words[.addPictureHint])
            Toggle(words[.showBlocks], systemImage: "square.dashed", isOn: $navigator.showsBlocks)
                .toggleStyle(.button)
                .labelStyle(.iconOnly)
                .hint(words[.showBlocks])
            Button(words[.removeBlock], systemImage: "trash", action: editor.removeSelection)
                .labelStyle(.iconOnly)
                .disabled(!editor.canRemoveSelection)
                .hint(words[.removeBlockHint])
            Button(words[.clearBlocks], systemImage: "eraser") { isAskingToClear = true }
                .labelStyle(.iconOnly)
                .disabled(!editor.isEditable)
                .hint(words[.clearBlocks])
                .sheet(isPresented: $isAskingToClear) {
                    DialogView(title: words[.clearAsk], message: words[.clearWhy], confirm: words[.clearBlocks], action: editor.clear)
                }
            Spacer(minLength: 0)
            ControlGroup {
                Button(words[.zoomOut], systemImage: "minus.magnifyingglass") { navigator.zoom(by: 1 / 1.25) }.hint(words[.zoomOut])
                Button(words[.fitWidth], systemImage: "arrow.left.and.right") { navigator.zoom = 1 }.hint(words[.fitWidth])
                Button(words[.zoomIn], systemImage: "plus.magnifyingglass") { navigator.zoom(by: 1.25) }.hint(words[.zoomIn])
            }
            .labelStyle(.iconOnly)
            .fixedSize()
        }
        .padding(.horizontal, 12)
        .frame(height: 44)
    }
}
