import MonCore
import SwiftUI

/// A small picture of a page. It is drawn when it comes into view.
struct PageThumbnail: View {
    let what: PagePicture
    @Environment(AppModel.self) private var model
    @State private var image: CGImage?

    var body: some View {
        ZStack {
            Rectangle().fill(.white)
            if let image = image ?? model.images.cachedThumbnail(what) {
                Image(decorative: image, scale: 1).resizable().scaledToFit()
            } else {
                ProgressView().controlSize(.small)
            }
        }
        .task(id: what) {
            image = model.images.cachedThumbnail(what)
            if image == nil { image = try? await model.images.thumbnail(what) }
        }
        .accessibilityHidden(true)
    }
}
