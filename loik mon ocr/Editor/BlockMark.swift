import MonCore
import SwiftUI

struct BlockMark: View {
    let place: BlockPlace
    let isSelected: Bool
    let open: () -> Void
    let remove: (() -> Void)?
    @Environment(\.theme) private var theme
    @Environment(\.words) private var words
    @State private var isHovered = false

    private var isFree: Bool { place.blocks.isEmpty }

    var body: some View {
        Button(action: open) {
            RoundedRectangle(cornerRadius: 3)
                .fill(color.opacity(isSelected ? 0.14 : isHovered ? 0.10 : 0.03))
                .overlay {
                    RoundedRectangle(cornerRadius: 3)
                        .strokeBorder(color.opacity(isSelected || isHovered ? 1 : 0.45), style: StrokeStyle(lineWidth: isSelected ? 2 : 1, dash: isFree ? [5, 4] : []))
                }
                .overlay {
                    if place.isBeingRead { ProgressView().controlSize(.small) } else if isFree { Image(systemName: "plus.circle.fill").foregroundStyle(color) }
                }
                .overlay(alignment: .topTrailing) {
                    if place.isPicture {
                        Image(systemName: "photo.fill").appFont(.caption).foregroundStyle(.white).padding(4).background(color, in: .rect(cornerRadius: 3)).padding(3)
                    }
                }
                .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .onHover { isHovered = $0 }
        .contextMenu {
            if let remove { Button(words[.removeBlock], systemImage: "trash", role: .destructive, action: remove) }
        }
        .hint(name)
        .accessibilityLabel(name)
    }

    private var color: Color { isFree ? .gold : place.isPicture ? .leaf : theme }
    private var name: String { isFree ? words[.freeHint] : place.isBeingRead ? words[.blockReading] : place.isPicture ? words[.picture] : words[.paragraph, place.number] }
}
