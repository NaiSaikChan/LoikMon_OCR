import MonCore
import SwiftUI

/// The picture of the page, with the blocks that the model found on it.
struct SheetPane: View {
    @Bindable var navigator: PageNavigator
    let editor: PageEditor
    @Environment(AppModel.self) private var model
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.words) private var words
    @State private var image: CGImage?
    @State private var isMissing = false
    @State private var zoomAtStart: Double?

    private static let margin = 18.0
    private var what: PagePicture? { navigator.document.picture(of: editor.key) }

    var body: some View {
        VStack(spacing: 0) {
            SheetTools(navigator: navigator, editor: editor)
            Divider()
            GeometryReader { space in
                ScrollViewReader { scroll in
                    ScrollView([.horizontal, .vertical]) {
                        sheet(width: max(120, (space.size.width - 2 * Self.margin) * navigator.zoom))
                            .padding(Self.margin)
                            .frame(minWidth: space.size.width, minHeight: space.size.height)
                    }
                    .onChange(of: editor.selection) { _, new in
                        guard let place = editor.blocks.first(where: { $0.id == new })?.content.place.boxes.first else { return }
                        withAnimation(reduceMotion ? nil : .smooth) { scroll.scrollTo(place) }
                    }
                }
            }
            .background(.ground)
            .gesture(
                MagnifyGesture()
                    .onChanged { value in
                        let start = zoomAtStart ?? navigator.zoom
                        zoomAtStart = start
                        navigator.zoom = min(PageNavigator.zooms.upperBound, max(PageNavigator.zooms.lowerBound, start * value.magnification))
                    }
                    .onEnded { _ in zoomAtStart = nil })
            .overlay(alignment: .bottom) {
                if let tool = navigator.tool {
                    Text(words[tool == .text ? .drawHint : .addPictureHint])
                        .appFont(.callout)
                        .padding(.horizontal, 14)
                        .padding(.vertical, 9)
                        .background(.regularMaterial, in: .capsule)
                        .padding(12)
                        .allowsHitTesting(false)
                }
            }
        }
        .task(id: what, load)
        .onExitCommand { navigator.tool = nil }
    }

    @ViewBuilder private func sheet(width: Double) -> some View {
        if let image {
            Image(decorative: image, scale: 1)
                .resizable()
                .interpolation(.high)
                .frame(width: width, height: width * Double(image.height) / Double(image.width))
                .overlay { BlockOverlay(navigator: navigator, editor: editor) }
                .shadow(color: .black.opacity(0.18), radius: 6, y: 2)
                .accessibilityElement(children: .contain)
                .accessibilityLabel(words[.original])
        } else if isMissing {
            Label(words[.fileDamaged], systemImage: "photo.badge.exclamationmark").foregroundStyle(.secondary)
        } else {
            ProgressView()
        }
    }

    private func load() async {
        guard let what else { return }
        isMissing = false
        image = model.images.cachedSheet(what)
        if image == nil {
            image = model.images.cachedThumbnail(what)  // shown until the sharp one is ready
            do { image = try await model.images.sheet(what) } catch is CancellationError {} catch { isMissing = true }
        }
        // The next page is usually wanted next.
        if let index = navigator.index, navigator.document.keys.indices.contains(index + 1), !Task.isCancelled,
            let next = navigator.document.picture(of: navigator.document.keys[index + 1])
        {
            _ = try? await model.images.sheet(next)
        }
    }
}
