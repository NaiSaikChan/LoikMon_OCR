import MonCore
import SwiftUI

/// A picture of the page, at its place in the text.
struct PictureRow: View {
    let page: PagePicture?
    let box: PageBox
    let select: () -> Void
    @Environment(AppModel.self) private var model
    @Environment(\.words) private var words
    @State private var image: CGImage?

    private static let most = 340.0  // points

    var body: some View {
        Button(action: select) {
            ZStack {
                if let image {
                    Image(decorative: image, scale: 2).resizable().scaledToFit()
                } else {
                    RoundedRectangle(cornerRadius: 4).fill(.quaternary).overlay { Image(systemName: "photo").foregroundStyle(.secondary) }
                        .frame(height: 120)
                }
            }
            .frame(maxWidth: image.map { CGFloat($0.width) / 2 }, maxHeight: Self.most, alignment: .leading)
            .clipShape(.rect(cornerRadius: 4))
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .padding(.vertical, 6)
        .accessibilityLabel(words[.picture])
        .task(id: box) {
            guard let page else { return }
            image = try? await model.images.part(box, of: page)
        }
    }
}
