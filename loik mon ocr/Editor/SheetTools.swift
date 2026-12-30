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
                .help(words[.drawHint])
            Toggle(words[.showBlocks], systemImage: "square.dashed", isOn: $navigator.showsBlocks)
                .toggleStyle(.button)
                .labelStyle(.iconOnly)
                .help(words[.showBlocks])
            Button(words[.clearBlocks], systemImage: "eraser") { isAskingToClear = true }
                .labelStyle(.iconOnly)
                .disabled(!editor.isEditable)
                .help(words[.clearBlocks])
                .confirmationDialog(words[.clearAsk], isPresented: $isAskingToClear) {
                    Button(words[.clearBlocks], role: .destructive) { editor.clear() }
                    Button(words[.cancel], role: .cancel) {}
                } message: {
                    Text(words[.clearWhy])
                }
            Spacer(minLength: 0)
            ControlGroup {
                Button(words[.zoomOut], systemImage: "minus.magnifyingglass") { navigator.zoom(by: 1 / 1.25) }.help(words[.zoomOut])
                Button(words[.fitWidth], systemImage: "arrow.left.and.right") { navigator.zoom = 1 }.help(words[.fitWidth])
                Button(words[.zoomIn], systemImage: "plus.magnifyingglass") { navigator.zoom(by: 1.25) }.help(words[.zoomIn])
            }
            .labelStyle(.iconOnly)
            .fixedSize()
        }
        .padding(.horizontal, 12)
        .frame(height: 44)
    }
}
