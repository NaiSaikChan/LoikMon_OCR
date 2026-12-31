import MonCore
import SwiftUI

struct ChaptersMenu: View {
    let isEmpty: Bool
    let removeAll: () -> Void
    @Environment(\.words) private var words

    var body: some View {
        Menu(words[.morePage], systemImage: "ellipsis.circle") {
            Button(words[.chaptersRemoveAll], systemImage: "trash", role: .destructive, action: removeAll).disabled(isEmpty)
        }
        .labelStyle(.iconOnly)
        .menuStyle(.button)
        .buttonStyle(.borderless)
        .menuIndicator(.hidden)
        .fixedSize()
    }
}
