import Foundation
import Observation

/// One document in the library: files, chosen pages, and the text of each page.
@MainActor @Observable
public final class BookDocument: Identifiable {
    public nonisolated let id: String
    @ObservationIgnored public nonisolated let folder: URL
    public internal(set) var info: DocumentInfo {
        didSet { if info.files != oldValue.files { keys = info.files.flatMap(\.keys) } }
    }
    public internal(set) var pages: [PageKey: Page]
    /// The chosen pages, in order.
    public private(set) var keys: [PageKey]

    init(info: DocumentInfo, folder: URL, pages: [PageKey: Page] = [:]) {
        (self.id, self.info, self.folder, self.pages) = (info.id, info, folder, pages)
        keys = info.files.flatMap(\.keys)
    }

    public var pagesFolder: URL { folder.appending(path: "pages") }
    public var ownCover: URL { folder.appending(path: "cover.jpg") }

    public func file(_ id: Int) -> SourceFile? { info.files.first { $0.id == id } }
    public func url(of file: SourceFile) -> URL { folder.appending(path: file.copy) }

    /// The pages that are still to be read.
    public var waiting: [PageKey] { keys.filter { pages[$0].map { $0.again != nil } ?? true } }
    public var readCount: Int { keys.count { pages[$0].map { $0.again == nil } ?? false } }
    public var checkedCount: Int { keys.count { pages[$0]?.isChecked ?? false } }
    /// The pages that the user should look at.
    public var doubtful: [PageKey] {
        keys.filter { pages[$0].map { !$0.isChecked && ($0.warning != nil || $0.status == .failed) } ?? false }
    }

    /// The chapters in the order of the pages.
    public var chapters: [Chapter] {
        keys.flatMap { key in
            (pages[key]?.chapterMarks ?? []).map { block, content in
                Chapter(id: .init(key: key, block: block), title: content.chapterTitle ?? "", level: content.place.chapter?.level ?? 1)
            }
        }
    }

    /// How a page is turned, and its part between header and footer.
    public func view(of key: PageKey) -> (turn: Int, body: PageBody) {
        if let page = pages[key], page.status == .read || page.status == .drawn { return (page.record.turn, page.record.body) }
        return (file(key.file)?.turns[key.page] ?? 0, .whole)
    }

    public var title: String { info.book.title.isEmpty ? info.title : info.book.title }
}
