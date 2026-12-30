import MonCore
import SwiftUI

/// The blocks on the picture, and the block that is being drawn.
struct BlockOverlay: View {
    let navigator: PageNavigator
    let editor: PageEditor
    @Environment(\.words) private var words
    @State private var drawn: PageBox?

    var body: some View {
        ZStack {
            if navigator.showsBlocks || navigator.tool != nil || editor.blocks.contains(where: \.isBeingRead) {
                BlockLayout {
                    ForEach(places) { place in
                        BlockMark(place: place, isSelected: place.blocks.contains { $0 == editor.selection }, open: { open(place) })
                            .layoutValue(key: PageBoxKey.self, value: place.id)
                            .id(place.id)
                    }
                    if let drawn {
                        Rectangle()
                            .fill(.tint.opacity(0.15))
                            .overlay { Rectangle().strokeBorder(.tint, lineWidth: 2) }
                            .layoutValue(key: PageBoxKey.self, value: drawn)
                    }
                }
                .allowsHitTesting(navigator.tool == nil)
            }
            if let tool = navigator.tool {
                GeometryReader { space in
                    Color.clear
                        .contentShape(.rect)
                        .gesture(marking(tool, in: space.size))
                        .pointerStyle(.rectSelection)
                }
            }
        }
    }

    /// Several paragraphs can be in one box, such as after a paragraph was split.
    private var places: [BlockPlace] {
        var out: [BlockPlace] = [], index: [PageBox: Int] = [:]
        for (number, block) in editor.blocks.enumerated() {
            for box in block.content.place.boxes {
                if let i = index[box] {
                    out[i].blocks.append(block.id)
                } else {
                    index[box] = out.count
                    out.append(BlockPlace(id: box, label: block.content.place.label, number: number + 1, blocks: [block.id], isBeingRead: block.isBeingRead, isPicture: block.content.isPicture))
                }
            }
        }
        for free in editor.free where index[free.box] == nil {
            index[free.box] = out.count
            out.append(BlockPlace(id: free.box, label: free.label, number: 0, blocks: [], isBeingRead: false, isPicture: false))
        }
        return out
    }

    private func open(_ place: BlockPlace) {
        guard !place.blocks.isEmpty else { return editor.draw(place.id, label: place.label) }
        // Clicking again goes to the next paragraph in this box.
        let now = place.blocks.firstIndex { $0 == editor.selection }
        editor.selection = place.blocks[now.map { ($0 + 1) % place.blocks.count } ?? 0]
    }

    private func marking(_ tool: MarkingTool, in size: CGSize) -> some Gesture {
        let box = { (value: DragGesture.Value) in
            PageBox(
                corner: (value.startLocation.x / size.width * 1000, value.startLocation.y / size.height * 1000),
                corner: (value.location.x / size.width * 1000, value.location.y / size.height * 1000))
        }
        return DragGesture(minimumDistance: 4)
            .onChanged { drawn = box($0) }
            .onEnded { value in
                drawn = nil
                switch tool {
                case .text: editor.draw(box(value))
                case .picture: editor.addPicture(box(value))
                }
            }
    }
}
