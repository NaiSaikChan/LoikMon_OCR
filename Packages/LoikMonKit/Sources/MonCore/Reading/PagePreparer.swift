import Foundation

/// Gets the pictures of pages ready: finds headers and footers, and leaves out empty pages. Runs away from the screen.
struct PagePreparer: Sendable {
    let source: any PageSource
    let model: String

    /// Pages of a PDF without their running headers. The second value has the pages with nothing on them.
    @concurrent
    func book(_ pages: [Int], of file: SourceFile, at url: URL, cutsMargins: Bool) async throws -> (ready: [PreparedPage], blank: [PageKey]) {
        let near = Margins.near
        let needed = Set(cutsMargins ? pages.flatMap { max(1, $0 - near)...min(file.pageCount, $0 + near) } : pages)
        let small = try await source.smallPictures(of: url, pages: needed.sorted()).mapValues { InkMap($0) }
        let bodies = cutsMargins ? Margins.bodies(of: pages, in: small) : [:]
        var ready: [PreparedPage] = [], blank: [PageKey] = []
        for page in pages {
            let key = PageKey(file: file.id, page: page)
            if small[page]?.isEmpty ?? false {
                blank.append(key)
                continue
            }
            var record = Page.Record()
            (record.model, record.body) = (model, bodies[page] ?? .whole)
            record.inside = await source.lettersInside(url, page: page, body: record.body)
            let image = try await source.picture(PagePicture(url: url, kind: .pdf, page: page, body: record.body))
            ready.append(PreparedPage(key: key, image: image, record: record))
        }
        return (ready, blank)
    }

    /// Pictures and turned pages are read as they are.
    @concurrent
    func whole(_ key: PageKey, of file: SourceFile, at url: URL) async throws -> PreparedPage {
        var record = Page.Record()
        (record.model, record.turn) = (model, file.turns[key.page] ?? 0)
        let image = try await source.picture(PagePicture(url: url, kind: file.kind, page: key.page, turn: record.turn))
        return PreparedPage(key: key, image: image, record: record)
    }

    /// The parts for the second look. Repeating is mostly caused by bad paper, so those pages are cleaned first. Not all
    /// pages are: it could take away faded strokes as well.
    @concurrent
    static func halves(_ image: RGBImage, clean: Bool) async -> [RGBImage] {
        PageCleaner.halves(clean ? PageCleaner.withoutShowThrough(image) : image)
    }

    @concurrent
    static func cleaned(_ image: RGBImage) async -> RGBImage { PageCleaner.withoutShowThrough(image) }

    @concurrent
    static func isEmptyPaper(_ image: RGBImage) async -> Bool {
        let gray = image.gray
        return gray.percentile(99.9) - gray.percentile(0.1) <= 40
    }

    @concurrent
    static func answers(_ replies: [ModelReply]) async -> [PageAnswer] { replies.map(PageAnswer.init) }
}
