import Foundation

extension Library {
    /// More letters than this are no title, also when the paragraph begins with one.
    private nonisolated static let longTitle = 200

    /// Looks for the printed table of contents, and begins a chapter at each of its titles. The chapters that the
    /// document has are kept when there is no such table. False when nothing was found.
    @discardableResult
    public func findChapters(in document: BookDocument) async -> Bool {
        let seen = document.pages, keys = document.keys
        var numbers: [Int: Int] = [:], count = 0  // pages in the files before
        for file in document.info.files {
            numbers[file.id] = count
            count += file.pageCount
        }
        let result = await Self.chapters(on: keys.compactMap { key in seen[key].map { (key, (numbers[key.file] ?? 0) + key.page, $0) } })
        guard contains(document) else { return false }
        guard !result.starts.isEmpty else {
            document.info.chapterSearch = ChapterSearch()
            save(document)
            return false
        }
        var pages = document.pages.mapValues { page in
            var page = page
            page.removeChapters()
            return page
        }
        var missing = result.missing
        for start in result.starts {
            // Changed meanwhile: the numbers of its blocks may be others now.
            guard var page = pages[start.key], document.pages[start.key]?.text == seen[start.key]?.text, page.again == nil else {
                missing.append(start.title)
                continue
            }
            let blocks = page.blocks
            if let i = start.block, blocks.indices.contains(i) {
                let isPrinted = TitleKey(blocks[i].text) == TitleKey(start.title)
                let isAbove = start.isRunIn || blocks[i].text.letterCount > Self.longTitle
                page.setChapter(ChapterMark(title: isPrinted ? "" : start.title, level: start.level, isAbove: isAbove), block: i)
            } else if let i = blocks.firstIndex(where: { !$0.isPicture }) {
                page.setChapter(ChapterMark(title: start.title, level: start.level, isAbove: true), block: i)
            } else {
                missing.append(start.title)
                continue
            }
            pages[start.key] = page
        }
        keepForUndo(document)
        for (key, page) in pages where page != document.pages[key] { save(page, key, of: document) }
        document.info.chapterSearch = ChapterSearch(contents: result.pages, missing: missing)
        save(document)
        return true
    }

    /// Does it by itself, once the document is read. When no table was found, pages that are read later may have it.
    public func findChaptersOnce(in document: BookDocument) async {
        guard document.info.chapterSearch?.contents.isEmpty ?? true, document.info.state == .done, document.chapters.isEmpty else { return }
        await findChapters(in: document)
    }

    @concurrent private nonisolated static func chapters(on pages: [(key: PageKey, number: Int, page: Page)]) async -> ContentsFinder.Result {
        ContentsFinder.find(in: pages.map { ContentsFinder.Page(key: $0.key, number: $0.number, blocks: $0.page.blocks) })
    }

    // MARK: Changes by the user

    /// Changes the title of a chapter in the table of contents, not in the text.
    public func setChapter(_ id: Chapter.ID, title: String? = nil, level: Int? = nil, in document: BookDocument) {
        guard var page = document.pages[id.key], page.again == nil, let old = page.chapterMarks.first(where: { $0.block == id.block })?.content,
            var mark = old.place.chapter
        else { return }
        if let title = title.map(StyledPiece.oneLine), !title.isEmpty { mark.title = !mark.isAbove && title == StyledPiece.oneLine(old.text) ? "" : title }
        if let level { mark.level = min(ChapterMark.levels.upperBound, max(ChapterMark.levels.lowerBound, level)) }
        page.setChapter(mark, block: id.block)
        if page != document.pages[id.key] { save(page, id.key, of: document) }
    }

    public func removeChapter(_ id: Chapter.ID, from document: BookDocument) {
        guard var page = document.pages[id.key], page.again == nil else { return }
        page.setChapter(nil, block: id.block)
        save(page, id.key, of: document)
    }

    public func removeAllChapters(from document: BookDocument) {
        keepForUndo(document)
        for (key, page) in document.pages where !page.chapterMarks.isEmpty {
            var page = page
            page.removeChapters()
            save(page, key, of: document)
        }
        document.info.chapterSearch?.missing = []
        save(document)
    }

    /// Begins a chapter from the table of contents at a paragraph that the user chose, or at the top of the page.
    public func addChapter(_ title: String, on key: PageKey, block: Int?, in document: BookDocument) {
        guard var page = document.pages[key], page.again == nil else { return }
        let blocks = page.blocks, texts = blocks.indices.filter { !blocks[$0].isPicture }
        guard let i = block.flatMap({ texts.contains($0) ? $0 : nil }) ?? texts.first else { return }
        // A long paragraph is no title: the title goes above it.
        let isAbove = block == nil || blocks[i].text.letterCount > Self.longTitle
        page.setChapter(ChapterMark(title: title, isAbove: isAbove), block: i)
        save(page, key, of: document)
        if let i = document.info.chapterSearch?.missing.firstIndex(of: title) {
            document.info.chapterSearch?.missing.remove(at: i)
            save(document)
        }
    }

    public func canUndoChapters(in document: BookDocument) -> Bool { chaptersBefore[document.id] != nil }

    /// Back to the chapters before the last search, or before all of them were removed.
    public func undoChapters(in document: BookDocument) {
        guard let before = chaptersBefore.removeValue(forKey: document.id) else { return }
        for key in document.pages.keys {
            guard var page = document.pages[key], page.again == nil else { continue }
            page.removeChapters()
            if let old = before.pages[key] { page.takeChapters(from: old) }
            if page != document.pages[key] { save(page, key, of: document) }
        }
        document.info.chapterSearch = before.search ?? ChapterSearch()
        save(document)
    }

    private func keepForUndo(_ document: BookDocument) {
        chaptersBefore[document.id] = document.chapters.isEmpty ? nil : ChaptersBefore(
            pages: document.pages.filter { !$1.chapterMarks.isEmpty }, search: document.info.chapterSearch)
    }

    struct ChaptersBefore { let pages: [PageKey: Page], search: ChapterSearch? }
}
