import MonCore
import SwiftUI
import UniformTypeIdentifiers

/// The cover of the book: its first page, a picture of the user, or none.
struct CoverPicker: View {
    let document: BookDocument
    @Binding var cover: BookDetails.Cover
    @Environment(AppModel.self) private var model
    @Environment(\.words) private var words
    @State private var own: CGImage?
    @State private var isBad = false

    var body: some View {
        VStack(spacing: 10) {
            preview
                .frame(width: 170, height: 230)
                .background(.background)
                .clipShape(.rect(cornerRadius: 6))
                .overlay { RoundedRectangle(cornerRadius: 6).strokeBorder(.separator) }
                .shadow(color: .black.opacity(0.12), radius: 4, y: 2)
            Picker(words[.cover], selection: $cover) {
                Text(words[.coverFirst]).tag(BookDetails.Cover.firstPage)
                Text(words[.coverOwn]).tag(BookDetails.Cover.ownPicture)
                Text(words[.coverNone]).tag(BookDetails.Cover.none)
            }
            .labelsHidden()
            if cover == .ownPicture { Button(words[own == nil ? .coverPick : .coverChange], systemImage: "photo", action: choose) }
            if isBad { Text(words[.coverType]).appFont(.caption).foregroundStyle(.red) }
        }
        .frame(width: 190)
        .task { await loadOwn() }
        .onChange(of: cover) { if cover == .ownPicture, own == nil { choose() } }
    }

    @ViewBuilder private var preview: some View {
        switch cover {
        case .firstPage:
            if let file = document.info.files.first { PageThumbnail(what: document.picture(of: 1, in: file)) }
        case .ownPicture:
            if let own { Image(decorative: own, scale: 1).resizable().scaledToFit() } else { Image(systemName: "photo").font(.largeTitle).foregroundStyle(.tertiary) }
        case .none:
            Text(words[.coverNone]).foregroundStyle(.secondary)
        }
    }

    private func loadOwn() async {
        own = try? await PageRenderer().image(of: PagePicture(url: document.ownCover, kind: .image, page: 1), size: .side(500))
    }

    private func choose() {
        let panel = NSOpenPanel()
        panel.allowedContentTypes = [.image]
        guard panel.runModal() == .OK, let url = panel.url else {
            if own == nil { cover = .firstPage }
            return
        }
        Task {
            do {
                // The size that is needed, as JPEG, whatever the picture was.
                let picture = try await model.images.cover(PagePicture(url: url, kind: .image, page: 1))
                try picture.jpeg.write(to: document.ownCover, options: .atomic)
                isBad = false
                await loadOwn()
            } catch {
                isBad = true
                if own == nil { cover = .firstPage }
            }
        }
    }
}
