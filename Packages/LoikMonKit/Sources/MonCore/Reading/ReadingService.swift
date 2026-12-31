import Foundation
import Observation

/// Reads the documents in the background, one after another.
///
/// What to do next is always decided from the state of the library, so pausing, reading a page again or choosing more
/// pages needs no queue. Only a block that the user draws is asked for directly, and goes before everything else. When
/// nothing is left to read, the model finds the place of each paragraph in the pictures.
@MainActor @Observable
public final class ReadingService {
    public enum Activity: Equatable, Sendable { case idle, openingModel, reading, readingBlock, findingBlocks }

    public private(set) var activity = Activity.idle
    /// The document that is being worked on.
    public private(set) var documentID: String?
    /// How long a page takes on this Mac.
    public private(set) var secondsPerPage: Double
    /// Its paragraphs are placed first.
    @ObservationIgnored public var watched: BookDocument.ID?
    /// Called when `secondsPerPage` was measured, to remember it.
    @ObservationIgnored public var onMeasured: ((Double) -> Void)?

    private struct DrawnBlock {
        let document: BookDocument, key: PageKey, box: PageBox
        let answer: CheckedContinuation<BlockReading, any Error>
    }
    private struct Paused: Error {}

    private static let layoutBatch = 4
    public static let usualSeconds = 10.0

    /// Pages whose pictures somebody waits for, such as to export them.
    @ObservationIgnored private var wanted: [BookDocument.ID: Set<PageKey>] = [:]
    private let library: Library
    private let reader: any PageReader
    private let source: any PageSource
    private let modelName: @MainActor () -> String
    private let chunk: Int  // pages prepared together
    @ObservationIgnored private var pace: Pace
    @ObservationIgnored private var drawn: [DrawnBlock] = []
    @ObservationIgnored private var isWorking = false
    @ObservationIgnored private var looksAgain = false
    @ObservationIgnored private var isOpen = false
    @ObservationIgnored private var begin = Date.now
    @ObservationIgnored private var stored: Set<PageKey> = []
    @ObservationIgnored private var withoutLayout: Set<String> = []  // asked in vain: not twice
    @ObservationIgnored private var closing: Task<Void, Never>?
    private let idleTime: Duration

    public init(
        library: Library, reader: any PageReader, source: any PageSource, memory: Int = SystemMemory.total,
        secondsPerPage: Double = ReadingService.usualSeconds, modelName: @escaping @MainActor () -> String
    ) {
        (self.library, self.reader, self.source, self.modelName) = (library, reader, source, modelName)
        self.secondsPerPage = secondsPerPage
        pace = Pace(memory: memory)
        chunk = memory < 12 << 30 ? 8 : 16
        idleTime = memory < 12 << 30 ? .seconds(45) : .seconds(600)
    }

    // MARK: Asked by the user

    /// Reads the pages of this document that are not read yet.
    public func start(_ document: BookDocument) {
        library.forgetFailures(document)
        library.setState(.queued, of: document)
        wake()
    }

    /// Stops after the pages that are being read right now.
    public func pause(_ document: BookDocument) {
        guard document.info.state == .queued else { return }
        library.forgetAgain(document)
        library.setState(.paused, of: document)
    }

    public func readAgain(_ key: PageKey, turn: Int, cutsMargins: Bool, of document: BookDocument) {
        library.askAgain(key, turn: turn, cutsMargins: cutsMargins, of: document)
        wake()
    }

    /// Reads a part of a page as soon as possible.
    public func readBlock(_ box: PageBox, on key: PageKey, of document: BookDocument) async throws -> BlockReading {
        library.startDrawing(key, of: document)
        return try await withCheckedThrowingContinuation { answer in
            drawn.append(DrawnBlock(document: document, key: key, box: box, answer: answer))
            wake()
        }
    }

    /// The pages on which the model has not looked for pictures yet.
    public func withoutPictures(_ keys: [PageKey], of document: BookDocument) -> [PageKey] {
        keys.filter { key in
            guard let page = document.pages[key] else { return false }
            return page.status == .read && page.layout == nil && page.again == nil && !withoutLayout.contains("\(document.id)/\(key)")
        }
    }

    /// Finds the pictures on these pages, before any other work. Returns when that is done, or cannot be done.
    public func findPictures(_ keys: [PageKey], of document: BookDocument) async {
        wanted[document.id] = Set(keys)
        defer { wanted[document.id] = nil }
        wake()
        while !Task.isCancelled, isWorking, wanted[document.id] != nil, !withoutPictures(keys, of: document).isEmpty {
            try? await Task.sleep(for: .milliseconds(100))
        }
    }

    /// The Mac is short of memory: fewer pages at once from now on.
    public func memoryIsShort() {
        pace.shrink()
        if activity == .idle { closing = Task { await close() } }
    }

    /// Lets go of the model, for example because a new one was installed. Waits for the pages being read.
    public func close() async {
        await reader.close()
        isOpen = false
    }

    /// Seconds until the document is read, or nil when that is not known.
    public func timeLeft(for document: BookDocument, now: Date = .now) -> Double? {
        guard documentID == document.id, activity == .reading || activity == .openingModel else { return nil }
        let left = document.waiting.count
        guard left > 0 else { return nil }
        let passed = activity == .reading ? now.timeIntervalSince(begin) : 0
        let rate = stored.count >= 4 ? passed / Double(stored.count) : secondsPerPage
        return max(5, rate * Double(left) - (stored.isEmpty ? passed : 0))
    }

    // MARK: The work

    /// Looks for work. Call it when documents may be waiting.
    public func wake() {
        looksAgain = true
        guard !isWorking else { return }
        isWorking = true
        closing?.cancel()
        Task {
            while looksAgain {
                looksAgain = false
                while await step() {}
            }
            isWorking = false
            closeLater()
        }
    }

    private func closeLater() {
        guard isOpen else { return }
        closing = Task { [idleTime] in
            try? await Task.sleep(for: idleTime)
            if !Task.isCancelled, !isWorking { await close() }
        }
    }

    /// Does the next piece of work. False when there is none.
    private func step() async -> Bool {
        if let next = drawn.first {
            documentID = next.document.id
            do {
                try await open()
                activity = .readingBlock
                await readDrawnBlocks()
            } catch {
                let waiting = drawn
                drawn = []
                for block in waiting { block.answer.resume(throwing: error) }
            }
            rest()
            return true
        }
        if nextWanted() != nil {
            do {
                try await open()
                await readDrawnBlocks()
            } catch {
                wanted = [:]
            }
            rest()
            return true
        }
        let queued = library.documents.filter { $0.info.state == .queued }
        if let document = queued.min(by: { $0.info.updated < $1.info.updated }) {
            await read(document)
            return true
        }
        guard isOpen, let (document, keys) = nextWithoutLayout() else { return false }
        await findBlocks(keys, of: document)
        return true
    }

    private func rest() { (activity, documentID) = (.idle, nil) }

    private func open() async throws {
        guard !isOpen else { return }
        activity = .openingModel
        try await reader.open()
        isOpen = true
    }

    private func check(_ document: BookDocument) throws {
        guard library.contains(document), document.info.state == .queued else { throw Paused() }
    }

    private func read(_ document: BookDocument) async {
        documentID = document.id
        do {
            try await open()
            try check(document)
            (activity, begin, stored) = (.reading, .now, [])
            while case let waiting = document.waiting, !waiting.isEmpty {  // a page can be asked for again meanwhile
                try await read(waiting, of: document)
            }
            markOddLengths(document)
            library.setState(.done, of: document)
            await library.findChaptersOnce(in: document)
        } catch is Paused {
        } catch {
            if library.contains(document), document.info.state == .queued {
                library.setState(.failed, of: document, problem: Self.problem(error), details: "\(error)")
            }
        }
        if stored.count >= 4 {
            secondsPerPage = Date.now.timeIntervalSince(begin) / Double(stored.count)
            onMeasured?(secondsPerPage)
        }
        rest()
    }

    private static func problem(_ error: any Error) -> DocumentInfo.Problem {
        switch error as? ReaderError {
        case .outOfMemory: .memory
        case .noModel: .noModel
        case .unknownModel: .unknownModel
        case .damagedModel: .damagedModel
        case nil: .other
        }
    }

    /// Pictures and turned pages are read as they are; the other pages of a PDF without their headers.
    private func read(_ waiting: [PageKey], of document: BookDocument) async throws {
        let preparer = PagePreparer(source: source, model: modelName())
        var single: [PageKey] = []
        for file in document.info.files {
            let mine = waiting.filter { $0.file == file.id }
            let url = document.url(of: file)
            var books: [Bool: [PageKey]] = [:]
            for key in mine {
                if file.kind == .image || file.turns[key.page] != nil {
                    single.append(key)
                } else {
                    books[document.pages[key]?.again?.cutsMargins ?? document.info.cutsMargins, default: []].append(key)
                }
            }
            for (cuts, keys) in books {
                try await inChunks(keys, of: document) { [self] keys in
                    let (ready, blank) = try await preparer.book(keys.map(\.page), of: file, at: url, cutsMargins: cuts)
                    for key in blank { store("", .blank, warning: nil, record: Page.Record(), key, of: document) }
                    try await read(ready, of: document)
                }
            }
        }
        try await inChunks(single, of: document) { [self] keys in
            var ready: [PreparedPage] = []
            for key in keys {
                guard let file = document.file(key.file) else { continue }
                ready.append(try await preparer.whole(key, of: file, at: document.url(of: file)))
            }
            try await read(ready, of: document)
        }
    }

    /// When a group of pages fails, finds the page that is the reason and goes on with the others.
    private func inChunks(_ keys: [PageKey], of document: BookDocument, _ work: ([PageKey]) async throws -> Void) async throws {
        for start in stride(from: 0, to: keys.count, by: chunk) {
            let group = Array(keys[start..<min(keys.count, start + chunk)])
            await readDrawnBlocks()
            try check(document)
            do {
                try await work(group)
            } catch let error where error is Paused || error is ReaderError {
                throw error
            } catch {
                for key in group where !stored.contains(key) {
                    await readDrawnBlocks()
                    try check(document)
                    do {
                        try await work([key])
                    } catch let error where error is Paused || error is ReaderError {
                        throw error
                    } catch where !stored.contains(key) {
                        library.storeFailure("\(error)", key, of: document)
                    } catch {}
                }
            }
        }
    }

    private func store(_ text: String, _ status: Page.Status, warning: Page.Warning?, record: Page.Record, _ key: PageKey, of document: BookDocument) {
        library.store(text, status, warning: warning, record: record, key, of: document)
        stored.insert(key)
    }

    /// Reads any number of pictures, as many at once as this Mac manages.
    private func inBatches(_ images: [RGBImage], then: (Range<Int>, [PageAnswer]) async throws -> Void) async throws {
        var at = 0
        while at < images.count {
            let range = at..<min(images.count, at + pace.size)
            let swap = SystemMemory.swap, start = ContinuousClock.now
            let replies: [ModelReply]
            do {
                replies = try await reader.read(Array(images[range]), .text)
            } catch ReaderError.outOfMemory where range.count > 1 {
                pace.shrink()
                continue
            }
            pace.note(pages: range.count, tokens: replies.reduce(0) { $0 + $1.tokens },
                      seconds: (ContinuousClock.now - start) / .seconds(1), swap: SystemMemory.swap - swap)
            try await then(range, PagePreparer.answers(replies))
            at = range.upperBound
        }
    }

    private func answers(_ images: [RGBImage]) async throws -> [PageAnswer] {
        var all: [PageAnswer] = []
        try await inBatches(images) { all += $1 }
        return all
    }

    private func read(_ prepared: [PreparedPage], of document: BookDocument) async throws {
        var pages = prepared
        if LengthCheck.median(pages.map { Double($0.record.inside) }) > 100 {  // pages of similar length together
            pages.sort { $0.record.inside > $1.record.inside }
        }
        var first: [PageAnswer] = []
        try await inBatches(pages.map(\.image)) { range, answers in
            for (i, answer) in zip(range, answers) {
                pages[i].record.read = answer.text.letterCount
                store(answer.text, .read, warning: answer.warning, record: pages[i].record, pages[i].key, of: document)
            }
            first += answers
            await readDrawnBlocks()
            try check(document)
        }
        try await secondLook(pages, first, of: document)
    }

    /// Reads pages that repeat, or whose length is odd, in two halves. Reading the whole page again gives the same.
    private func secondLook(_ pages: [PreparedPage], _ first: [PageAnswer], of document: BookDocument) async throws {
        guard let file = pages.first?.key.file else { return }
        let usual = LengthCheck.usual(document.pages.filter { $0.key.file == file }.values)
        for (page, old) in zip(pages, first) {
            let distance = LengthCheck.distance(page.record, usual: usual)
            guard old.warning != nil || distance > LengthCheck.allowed else { continue }
            let halves = await PagePreparer.halves(page.image, clean: old.warning != nil)
            guard halves.count == 2 else { continue }
            let parts = try await answers(halves)
            let text = parts.map(\.text).filter { !$0.isEmpty }.joined(separator: "\n\n")
            var record = page.record
            (record.read, record.inHalves) = (text.letterCount, true)
            guard parts.allSatisfy({ $0.warning == nil }), old.warning != nil || LengthCheck.distance(record, usual: usual) < distance else { continue }
            store(text, .read, warning: nil, record: record, page.key, of: document)
            await readDrawnBlocks()
            try check(document)
        }
    }

    /// Points out pages whose length differs from what the text inside the PDF leads to expect.
    private func markOddLengths(_ document: BookDocument) {
        for file in document.info.files {
            let usual = LengthCheck.usual(document.pages.filter { $0.key.file == file.id }.values)
            for key in file.keys {
                guard let usual, let page = document.pages[key], page.status == .read, page.warning == nil,
                    LengthCheck.distance(page.record, usual: usual) > LengthCheck.allowed
                else { continue }
                library.setWarning(Double(page.record.read) < Double(page.record.inside) * usual ? .missing : .repeats, key, of: document)
            }
        }
    }

    // MARK: Drawn blocks

    /// What somebody waits for. Also called between two groups of pages, so that nobody waits for a whole book.
    private func readDrawnBlocks() async {
        await readAllDrawn()
        while let (document, keys) = nextWanted() {
            await findBlocks(keys, of: document)
            await readAllDrawn()
        }
    }

    private func readAllDrawn() async {
        while !drawn.isEmpty {
            let block = drawn.removeFirst()
            do {
                guard let file = block.document.file(block.key.file) else { throw CancellationError() }
                let view = block.document.view(of: block.key)
                let image = try await source.picture(
                    PagePicture(url: block.document.url(of: file), kind: file.kind, page: block.key.page, turn: view.turn, body: view.body, box: block.box))
                var answer = PageAnswer(text: "", warning: nil)
                if await !PagePreparer.isEmptyPaper(image) {
                    answer = try await answers([image])[0]
                    if answer.warning != nil { answer = try await answers([PagePreparer.cleaned(image)])[0] }
                }
                block.answer.resume(returning: BlockReading(
                    paragraphs: ModelAnswer.paragraphs(of: answer.text), isDoubtful: !answer.text.isEmpty && answer.warning != nil))
            } catch {
                block.answer.resume(throwing: error)
            }
        }
    }

    // MARK: Where the paragraphs are

    private var layoutBatch: Int { min(Self.layoutBatch, pace.most) }

    private func nextWanted() -> (BookDocument, [PageKey])? {
        for document in library.documents {
            guard let keys = wanted[document.id] else { continue }
            let left = withoutPictures(document.keys.filter(keys.contains), of: document)
            if !left.isEmpty { return (document, Array(left.prefix(layoutBatch))) }
        }
        return nil
    }

    private func nextWithoutLayout() -> (BookDocument, [PageKey])? {
        let documents = library.documents.sorted {
            ($0.id == watched ? 1 : 0, $0.info.updated) > ($1.id == watched ? 1 : 0, $1.info.updated)
        }
        for document in documents {
            let keys = withoutPictures(document.keys, of: document)
            if !keys.isEmpty { return (document, Array(keys.prefix(layoutBatch))) }
        }
        return nil
    }

    private func findBlocks(_ keys: [PageKey], of document: BookDocument) async {
        let before = (activity, documentID)
        (activity, documentID) = (.findingBlocks, document.id)
        defer { (activity, documentID) = before }
        // Until the answer is there they still count as not looked at: somebody may be waiting for their pictures.
        func giveUp(_ keys: [PageKey]) { withoutLayout.formUnion(keys.map { "\(document.id)/\($0)" }) }
        var images: [RGBImage] = [], found: [PageKey] = []
        for key in keys {
            guard let file = document.file(key.file) else {
                giveUp([key])
                continue
            }
            let view = document.view(of: key)
            let what = PagePicture(url: document.url(of: file), kind: file.kind, page: key.page, turn: view.turn, body: view.body)
            guard let image = try? await source.picture(what) else {
                giveUp([key])
                continue
            }
            images.append(image)
            found.append(key)
        }
        do {
            let replies = try await reader.read(images, .layout)
            for (key, (reply, image)) in zip(found, zip(replies, images)) {
                library.storeLayout(await PagePreparer.layout(reply, on: image), key, of: document)
            }
        } catch ReaderError.outOfMemory where images.count > 1 {
            pace.shrink()
        } catch {
            giveUp(found)  // the text can be corrected without the places
        }
    }
}
