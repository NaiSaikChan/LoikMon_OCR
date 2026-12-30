import CoreGraphics
import Foundation
import MonCore

/// Pictures of pages for the screen. The ones that were shown last are kept.
final class PageImages {
    private final class Entry {
        let image: CGImage
        init(_ image: CGImage) { self.image = image }
    }

    private let sheets = NSCache<NSString, Entry>(), thumbnails = NSCache<NSString, Entry>()
    // A large page and the small ones do not wait for each other.
    private let sheetRenderer = PageRenderer(), thumbnailRenderer = PageRenderer()

    /// Sharp on a Retina screen, also when it is enlarged a little.
    private static let sheetWidth = 2400
    private static let thumbnailSide = 320

    init() {
        sheets.countLimit = SystemMemory.isSmall ? 3 : 10
        thumbnails.countLimit = 400
    }

    private static func name(_ what: PagePicture) -> NSString {
        "\(what.url.path) \(what.page) \(what.turn) \(what.body.top) \(what.body.bottom)" as NSString
    }

    func cachedSheet(_ what: PagePicture) -> CGImage? { sheets.object(forKey: Self.name(what))?.image }
    func cachedThumbnail(_ what: PagePicture) -> CGImage? { thumbnails.object(forKey: Self.name(what))?.image }

    func sheet(_ what: PagePicture) async throws -> CGImage {
        if let image = cachedSheet(what) { return image }
        let image = try await sheetRenderer.image(of: what, size: .width(Self.sheetWidth))
        sheets.setObject(Entry(image), forKey: Self.name(what))
        return image
    }

    /// A part of a page, for the screen.
    func part(_ box: PageBox, of page: PagePicture) async throws -> CGImage {
        guard let part = PageRenderer.part(box, of: try await sheet(page)) else { throw ImportProblem.damaged }
        return part
    }

    func thumbnail(_ what: PagePicture) async throws -> CGImage {
        if let image = cachedThumbnail(what) { return image }
        let image = try await thumbnailRenderer.image(of: what, size: .side(Self.thumbnailSide))
        thumbnails.setObject(Entry(image), forKey: Self.name(what))
        return image
    }

    func cover(_ what: PagePicture) async throws -> (jpeg: Data, width: Int, height: Int) { try await thumbnailRenderer.cover(what) }

    func pictures(_ boxes: [PageBox], of page: PagePicture) async throws -> [PageBox: ExportPicture] {
        try await thumbnailRenderer.pictures(boxes, of: page)
    }

    func forget() {
        sheets.removeAllObjects()
        thumbnails.removeAllObjects()
    }
}
