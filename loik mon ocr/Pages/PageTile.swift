import MonCore
import SwiftUI

/// One page of a file that can be chosen and turned.
struct PageTile: View {
    let what: PagePicture
    let number: Int
    let isChosen: Bool
    let isRead: Bool
    /// Nil when there is nothing to choose.
    let choose: (() -> Void)?
    let turn: () -> Void
    @Environment(\.words) private var words
    @State private var isHovered = false

    var body: some View {
        VStack(spacing: 6) {
            Button { choose?() } label: {
                PageThumbnail(what: what)
                    .frame(width: 100, height: 132)
                    .clipShape(.rect(cornerRadius: 6))
                    .opacity(isChosen ? 1 : 0.6)
                    .overlay {
                        RoundedRectangle(cornerRadius: 6)
                            .strokeBorder(isChosen && choose != nil ? AnyShapeStyle(.tint) : AnyShapeStyle(.separator), lineWidth: isChosen && choose != nil ? 3 : 1)
                    }
                    .overlay(alignment: .topLeading) {
                        if isChosen, choose != nil { Image(systemName: "checkmark.circle.fill").font(.title2).foregroundStyle(.white, .tint).padding(6) }
                    }
                    .contentShape(.rect)
            }
            .buttonStyle(.plain)
            .overlay(alignment: .bottomTrailing) {
                Button(words[.turn], systemImage: "rotate.right", action: turn)
                    .labelStyle(.iconOnly)
                    .buttonStyle(.bordered)
                    .controlSize(.small)
                    .background(.regularMaterial, in: .rect(cornerRadius: 6))
                    .padding(5)
                    .opacity(isHovered || choose == nil ? 1 : 0)
                    .help(words[.againTurn])
            }
            .accessibilityLabel(words[.page, number])
            .accessibilityAddTraits(isChosen ? .isSelected : [])
            HStack(spacing: 4) {
                Text(words.digits(number))
                if isRead { Text(words[.readMark]).foregroundStyle(.leaf) }
            }
            .appFont(.caption)
        }
        .onHover { isHovered = $0 }
    }
}
