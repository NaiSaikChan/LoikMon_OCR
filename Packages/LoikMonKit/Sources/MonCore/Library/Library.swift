import Foundation
import Observation

/// All documents of the user, each in a folder of its own:
///
///     ID/document.json        title, files, chosen pages, state
///     ID/NAME.pdf             a copy of each file that was added
///     ID/cover.jpg            the user's own picture for the cover
///     ID/pages/1-0003.json    page 3 of the first file: as it was read, and with the corrections
///
/// Every change is written at once, so nothing is lost when the app ends. Nothing here is ever sent anywhere.
@MainActor @Observable
public final class Library {
    public private(set) var documents: [BookDocument] = []
    public private(set) var isLoaded = false
    /// Set when something could not be written, for example because the disk is full.
    public var writeProblem: String?
    @ObservationIgnored public nonisolated let folder: URL
    private var beforeReplacing: [String: [PageKey: Page]] = [:]
    var chaptersBefore: [String: ChaptersBefore] = [:]

    public init(folder: URL) { self.folder = folder }

    // MARK: Files on disk

    private struct Loaded: Sendable { let info: DocumentInfo, folder: URL, pages: [PageKey: Page] }

    public func load() async {
        guard !isLoaded else { return }
        let found = await Self.read(folder)
        documents = found.map { BookDocument(info: $0.info, folder: $0.folder, pages: $0.pages) }
        for document in documents where document.info.state == .queued {  // the app ended while it was reading
            document.info.state = .paused
            forgetAgain(document)
            save(document)
        }
        isLoaded = true
    }

    @concurrent private nonisolated static func read(_ folder: URL) async -> [Loaded] {
        let files = FileManager.default
        let folders = (try? files.contentsOfDirectory(at: folder, includingPropertiesForKeys: nil)) ?? []
        return folders.compactMap { folder in
            guard let data = try? Data(contentsOf: folder.appending(path: "document.json")),
                let info = try? JSONDecoder().decode(DocumentInfo.self, from: data)
            else { return nil }
            var pages: [PageKey: Page] = [:]
            for file in (try? files.contentsOfDirectory(at: folder.appending(path: "pages"), includingPropertiesForKeys: nil)) ?? [] {
                guard let key = PageKey(file.deletingPathExtension().lastPathComponent), let data = try? Data(contentsOf: file) else { continue }
                pages[key] = try? JSONDecoder().decode(Page.self, from: data)
                pages[key]?.orderMarks()
            }
            return Loaded(info: info, folder: folder, pages: pages)
        }
        .sorted { $0.info.updated > $1.info.updated }
    }

    private func write(_ value: some Encodable, to url: URL) {
        do {
            let encoder = JSONEncoder()
            encoder.outputFormatting = [.sortedKeys, .withoutEscapingSlashes]
            try encoder.encode(value).write(to: url, options: .atomic)
        } catch {
            writeProblem = error.localizedDescription
        }
    }

    func save(_ document: BookDocument) {
        document.info.updated = .now
        write(document.info, to: document.folder.appending(path: "document.json"))
    }

    func save(_ page: Page, _ key: PageKey, of document: BookDocument) {
        document.pages[key] = page
        write(page, to: document.pagesFolder.appending(path: "\(key).json"))
    }

    func contains(_ document: BookDocument) -> Bool { documents.contains { $0 === document } }

    // MARK: Documents

    public func create() throws -> BookDocument {
        let id = UUID().uuidString
        let document = BookDocument(info: DocumentInfo(id: id), folder: folder.appending(path: id))
        try FileManager.default.createDirectory(at: document.pagesFolder, withIntermediateDirectories: true)
        documents.insert(document, at: 0)
        save(document)
        return document
    }

    /// Copies a file into the document. `source` looks into the file to find out what it is.
    public func add(_ url: URL, to document: BookDocument, source: any PageSource) async throws {
        let contents = try await source.inspect(url)
        let name = "\(UUID().uuidString).\(url.pathExtension.lowercased())"
        try await Self.copy(url, to: document.folder.appending(path: name))
        // Another file can have arrived while this one was copied.
        let id = 1 + (document.info.files.map(\.id).max() ?? 0)
        document.info.files.append(SourceFile(id: id, name: url.lastPathComponent, kind: contents.kind, copy: name, pageCount: contents.pageCount))
        if document.info.title.isEmpty { document.info.title = url.deletingPathExtension().lastPathComponent }
        save(document)
    }

    @concurrent private nonisolated static func copy(_ url: URL, to target: URL) async throws {
        do { try FileManager.default.copyItem(at: url, to: target) } catch { throw ImportProblem.copy(error.localizedDescription) }
    }

    public func remove(_ file: SourceFile, from document: BookDocument) {
        guard document.info.state != .queued else { return }
        document.info.files.removeAll { $0.id == file.id }
        for key in document.pages.keys where key.file == file.id {
            document.pages[key] = nil
            try? FileManager.default.removeItem(at: document.pagesFolder.appending(path: "\(key).json"))
        }
        try? FileManager.default.removeItem(at: document.url(of: file))
        save(document)
    }

    public func delete(_ document: BookDocument) {
        documents.removeAll { $0 === document }
        do { try FileManager.default.removeItem(at: document.folder) } catch { writeProblem = error.localizedDescription }
    }

    public func rename(_ document: BookDocument, to title: String) {
        let title = title.trimmed
        guard !title.isEmpty, title != document.info.title else { return }
        document.info.title = title
        save(document)
    }

    public func setFiles(_ files: [SourceFile], of document: BookDocument) {
        guard document.info.state != .queued, Set(files.map(\.id)) == Set(document.info.files.map(\.id)), files != document.info.files else { return }
        document.info.files = files
        save(document)
    }

    public func setCutsMargins(_ cuts: Bool, of document: BookDocument) {
        guard document.info.cutsMargins != cuts else { return }
        document.info.cutsMargins = cuts
        save(document)
    }

    public func setBook(_ book: BookDetails, of document: BookDocument) {
        var book = book
        if book.title == document.info.title { book.title = "" }
        guard book != document.info.book else { return }
        document.info.book = book
        save(document)
    }

    func setState(_ state: DocumentInfo.State, of document: BookDocument, problem: DocumentInfo.Problem? = nil, details: String = "") {
        document.info.state = state
        document.info.problem = problem
        document.info.problemDetails = details
        save(document)
    }

    // MARK: Pages

    /// Keeps what the model read. A page that is read again loses its corrections, as the user was told.
    func store(_ text: String, _ status: Page.Status, warning: Page.Warning?, record: Page.Record, _ key: PageKey, of document: BookDocument) {
        guard contains(document) else { return }  // deleted meanwhile
        let old = document.pages[key]
        if old?.status == .drawn, old?.again == nil { return }  // the user began to draw blocks on it meanwhile
        var page = Page(status: status)
        (page.warning, page.record, page.read, page.text) = (warning, record, text, text)
        if let old { page.takeChapters(from: old) }
        save(page, key, of: document)
    }

    /// A page that could not be read. When it was read before, the older text stays.
    func storeFailure(_ why: String, _ key: PageKey, of document: BookDocument) {
        guard contains(document) else { return }
        var page = document.pages[key] ?? Page(status: .failed)
        page.again = nil
        page.problem = why
        save(page, key, of: document)
    }

    func storeLayout(_ blocks: [LayoutBlock], _ key: PageKey, of document: BookDocument) {
        guard contains(document), var page = document.pages[key] else { return }
        page.setLayout(blocks)
        save(page, key, of: document)
    }

    func setWarning(_ warning: Page.Warning, _ key: PageKey, of document: BookDocument) {
        guard var page = document.pages[key] else { return }
        page.warning = warning
        save(page, key, of: document)
    }

    /// The user draws a block on this page. A page without text is from now on read by its drawn blocks only.
    func startDrawing(_ key: PageKey, of document: BookDocument) {
        let old = document.pages[key]
        if let old, old.status == .read || old.status == .drawn || old.again != nil { return }
        var page = Page(status: .drawn)
        page.record.turn = document.file(key.file)?.turns[key.page] ?? 0
        (page.text, page.places, page.pictures) = (old?.text ?? "", old?.places, old?.pictures)
        save(page, key, of: document)
    }

    /// The user's corrections.
    public func saveBlocks(_ blocks: [TextBlock], isCleared: Bool, hidden: [PageBox] = [], _ key: PageKey, of document: BookDocument) {
        guard contains(document), var page = document.pages[key], page.again == nil else { return }
        page.isCleared = isCleared
        page.hidden = hidden.isEmpty ? nil : hidden
        page.setBlocks(blocks)
        guard page != document.pages[key] else { return }
        save(page, key, of: document)
    }

    public func setChecked(_ isChecked: Bool, _ key: PageKey, of document: BookDocument) {
        guard var page = document.pages[key], page.again == nil, page.isChecked != isChecked else { return }
        page.isChecked = isChecked
        save(page, key, of: document)
    }

    /// Back to what was read.
    public func restore(_ key: PageKey, of document: BookDocument) {
        guard var page = document.pages[key], page.again == nil else { return }
        (page.text, page.places, page.pictures, page.hidden, page.isChecked, page.isCleared) = (page.read, nil, nil, nil, false, false)
        if let old = document.pages[key] { page.takeChapters(from: old) }
        save(page, key, of: document)
    }

    func askAgain(_ key: PageKey, turn: Int, cutsMargins: Bool, of document: BookDocument) {
        guard var page = document.pages[key], let i = document.info.files.firstIndex(where: { $0.id == key.file }) else { return }
        document.info.files[i].turns[key.page] = turn == 0 ? nil : turn
        page.again = Page.Again(cutsMargins: cutsMargins)
        save(page, key, of: document)
        setState(.queued, of: document)
    }

    /// Pages that were to be read again keep the text they have.
    func forgetAgain(_ document: BookDocument) {
        for (key, page) in document.pages where page.again != nil {
            var page = page
            page.again = nil
            save(page, key, of: document)
        }
    }

    /// Pages that failed are read once more.
    func forgetFailures(_ document: BookDocument) {
        for key in document.keys where document.pages[key]?.status == .failed {
            document.pages[key] = nil
            try? FileManager.default.removeItem(at: document.pagesFolder.appending(path: "\(key).json"))
        }
    }

    // MARK: Find and replace

    public struct Found: Identifiable, Sendable {
        public let id: PageKey
        public let count: Int
        public let before: String, match: String, after: String
    }

    public func find(_ what: String, in document: BookDocument) -> [Found] {
        let what = SpellingRules.ordered(what.composed)
        guard !what.isEmpty else { return [] }
        return document.keys.compactMap { key in
            guard let page = document.pages[key], !page.text.isEmpty else { return nil }
            let text = StyledPiece.plain(page.text)
            let parts = text.components(separatedByExactly: what)
            guard parts.count > 1 else { return nil }
            let after = parts.dropFirst().joined(separator: what)
            return Found(id: key, count: parts.count - 1, before: String(parts[0].suffix(30)), match: what, after: String(after.prefix(30)))
        }
    }

    /// Replaces a text on all pages. Returns how many times it was found.
    @discardableResult
    public func replace(_ what: String, with by: String, in document: BookDocument) -> Int {
        let what = SpellingRules.ordered(what.composed), by = SpellingRules.ordered(by.composed)
        guard !(what + by).contains(where: \.isNewline) else { return 0 }
        var before: [PageKey: Page] = [:], count = 0
        for hit in find(what, in: document) {
            guard var page = document.pages[hit.id], page.again == nil else { continue }
            before[hit.id] = page
            // By paragraph, so that each one keeps its place in the picture.
            page.setBlocks(page.blocks.map { TextBlock(text: StyledPiece.replacing(what, with: by, in: $0.text), place: $0.place) })
            save(page, hit.id, of: document)
            count += hit.count
        }
        beforeReplacing[document.id] = before
        return count
    }

    public func canUndoReplacing(in document: BookDocument) -> Bool { beforeReplacing[document.id]?.isEmpty == false }

    public func undoReplacing(in document: BookDocument) {
        for (key, old) in beforeReplacing.removeValue(forKey: document.id) ?? [:] {
            guard var page = document.pages[key] else { continue }
            (page.text, page.places) = (old.text, old.places)
            save(page, key, of: document)
        }
    }
}
