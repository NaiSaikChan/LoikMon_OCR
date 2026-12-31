import Foundation
import Observation

/// Edits the paragraphs of one page: join, split, move, draw, undo. Changes are saved by themselves shortly after.
@MainActor @Observable
public final class PageEditor {
    /// Where the cursor should go. Places are counted in UTF-16 units of the text without its marks.
    public struct Cursor: Equatable, Sendable {
        public let block: EditorBlock.ID
        public let range: NSRange
        private let stamp = UUID()  // the same place can be asked for twice
    }

    /// Something to tell the user after a change.
    public enum Notice: Equatable, Sendable {
        case nothingInBlock, doubtfulBlock, replacedBlocks(Int), removed, pictureRemoved, cleared, blockFailed(String), memoryFull, noModel
    }

    private struct Snapshot { var blocks: [EditorBlock], free: [LayoutBlock], hidden: [PageBox], isCleared: Bool, selection: EditorBlock.ID? }

    private static let historyLength = 200
    private static let typingPause = 1.2  // seconds
    private static let saveDelay = Duration.milliseconds(900)

    public let key: PageKey
    public let document: BookDocument
    public private(set) var blocks: [EditorBlock] = []
    /// Blocks that the model saw, but that no paragraph belongs to.
    public private(set) var free: [LayoutBlock] = []
    public private(set) var isCleared = false
    /// Boxes of blocks that the user removed.
    private var hidden: [PageBox] = []
    public private(set) var hasUnsavedChanges = false
    public var selection: EditorBlock.ID?
    public var cursor: Cursor?
    public var notice: Notice?

    private var past: [Snapshot] = []
    private var future: [Snapshot] = []
    @ObservationIgnored private var lastTyped: (id: EditorBlock.ID, at: Date)?
    @ObservationIgnored private var saving: Task<Void, Never>?
    @ObservationIgnored private var seen: Page?
    @ObservationIgnored private var seenLayout: [LayoutBlock]?
    private let library: Library
    private let reading: ReadingService

    public init(_ key: PageKey, of document: BookDocument, library: Library, reading: ReadingService) {
        (self.key, self.document, self.library, self.reading) = (key, document, library, reading)
        reload()
    }

    public var page: Page? { document.pages[key] }
    public var canUndo: Bool { !past.isEmpty }
    public var canRedo: Bool { !future.isEmpty }
    /// Whether the text can be changed right now.
    public var isEditable: Bool { page.map { $0.again == nil } ?? false }
    public var plainText: String { blocks.map(\.plainText).filter { !$0.isEmpty }.joined(separator: "\n\n") }

    // MARK: The page in the library

    private func reload() {
        (seen, seenLayout) = (page, page?.layout)
        (past, future, lastTyped) = ([], [], nil)
        blocks = page.map(Self.blocks) ?? []
        (isCleared, hidden) = (page?.isCleared ?? false, page?.hidden ?? [])
        free = page?.blocksWithoutText(besides: blocks.map(\.content)) ?? []
        (selection, cursor) = (nil, nil)
    }

    /// There is always a paragraph to type in, also on a page that has only pictures.
    private static func blocks(of page: Page) -> [EditorBlock] {
        let blocks = page.blocks.map { EditorBlock($0) }
        return page.status == .failed ? blocks : withParagraph(blocks)
    }

    private static func withParagraph(_ blocks: [EditorBlock]) -> [EditorBlock] {
        blocks.contains { !$0.content.isPicture } ? blocks : blocks + [EditorBlock()]
    }

    /// The model found the pictures of the page. They also go into the older states, or undoing would remove them.
    private func takePictures() {
        guard let page, page.layout != seenLayout else { return }
        seenLayout = page.layout
        placeRest(on: page.layout ?? [])
        let fresh = page.blocks
        for (i, picture) in fresh.enumerated() where picture.isPicture && !blocks.contains(where: { $0.content == picture }) {
            let new = EditorBlock(picture)
            func insert(into blocks: inout [EditorBlock]) {
                let now = blocks
                func isSame(_ a: TextBlock, _ b: EditorBlock) -> Bool { a.isPicture ? a == b.content : a.text == b.content.text }
                let before = fresh[..<i].reversed().firstNonNil { old in now.lastIndex { isSame(old, $0) } }
                let after = fresh[(i + 1)...].firstNonNil { old in now.firstIndex { isSame(old, $0) } }
                blocks.insert(new, at: before.map { $0 + 1 } ?? after ?? Self.position(of: picture.place.boxes[0], in: now))
            }
            insert(into: &blocks)
            for i in past.indices where !past[i].isCleared { insert(into: &past[i].blocks) }
            for i in future.indices where !future[i].isCleared { insert(into: &future[i].blocks) }
        }
    }

    /// The user drew a block before the places of the paragraphs were known.
    private func placeRest(on layout: [LayoutBlock]) {
        guard !isCleared, blocks.contains(where: { !$0.content.isPicture && !$0.content.place.boxes.isEmpty }) else { return }
        for (i, block) in Page.placingRest(of: blocks.map(\.content), on: layout).enumerated() { blocks[i].content.place = block.place }
        placeOlderStates()
        free = page?.blocksWithoutText(besides: blocks.map(\.content)) ?? []
    }

    /// Undoing keeps the places that were found since.
    private func placeOlderStates() {
        let places = Dictionary(uniqueKeysWithValues: blocks.map { ($0.id, $0.content.place) })
        func placed(_ blocks: [EditorBlock]) -> [EditorBlock] {
            blocks.map { block in
                guard block.content.place.boxes.isEmpty, let place = places[block.id] else { return block }
                return EditorBlock(TextBlock(text: block.content.text, place: place), id: block.id, isBeingRead: block.isBeingRead)
            }
        }
        for i in past.indices { past[i].blocks = placed(past[i].blocks) }
        for i in future.indices { future[i].blocks = placed(future[i].blocks) }
    }

    /// Call it when the page in the library may have changed: it was read again, or the places were found.
    public func pageChanged() {
        guard page != seen, !blocks.contains(where: \.isBeingRead) else { return }
        if hasUnsavedChanges, page?.again == nil, page?.read == seen?.read { saveNow() }
        guard let page, page.read == seen?.read else { return reload() }
        takePictures()
        let fresh = Self.blocks(of: page).map(\.content)
        guard fresh.map(\.text) == blocks.map(\.content.text), fresh.map(\.isPicture) == blocks.map(\.content.isPicture) else { return reload() }
        for i in blocks.indices { blocks[i].content.place = fresh[i].place }
        placeOlderStates()
        free = page.blocksWithoutText(besides: fresh)
        (isCleared, hidden) = (page.isCleared, page.hidden ?? [])
        seen = page
    }

    private func touched() {
        hasUnsavedChanges = true
        saving?.cancel()
        saving = Task {
            try? await Task.sleep(for: Self.saveDelay)
            if !Task.isCancelled { saveNow() }
        }
    }

    public func saveNow() {
        saving?.cancel()
        guard hasUnsavedChanges else { return }
        takePictures()
        hasUnsavedChanges = false
        library.saveBlocks(blocks.filter { !$0.isBeingRead }.map(\.content), isCleared: isCleared, hidden: hidden, key, of: document)
        seen = page
    }

    // MARK: Undo

    private var snapshot: Snapshot { Snapshot(blocks: blocks, free: free, hidden: hidden, isCleared: isCleared, selection: selection) }

    private func remember() {
        past.append(snapshot)
        if past.count > Self.historyLength { past.removeFirst() }
        future = []
        lastTyped = nil
        notice = nil  // its button would undo this step instead
    }

    private func change(_ body: () -> Void) {
        guard isEditable else { return }
        remember()
        body()
        touched()
    }

    private func show(_ snapshot: Snapshot) {
        (blocks, free, hidden, isCleared, selection) = (snapshot.blocks, snapshot.free, snapshot.hidden, snapshot.isCleared, snapshot.selection)
        lastTyped = nil
        notice = nil
        touched()
    }

    public func undo() {
        guard isEditable, let last = past.popLast() else { return }
        future.append(snapshot)
        show(last)
    }

    public func redo() {
        guard isEditable, let next = future.popLast() else { return }
        past.append(snapshot)
        show(next)
    }

    // MARK: Text

    public func index(of id: EditorBlock.ID?) -> Int? { blocks.firstIndex { $0.id == id } }

    /// The user typed. Typing without a longer pause is undone in one step.
    public func setText(_ text: String, of id: EditorBlock.ID, now: Date = .now) {
        guard isEditable, let i = index(of: id), blocks[i].content.text != text else { return }
        if lastTyped?.id != id || now.timeIntervalSince(lastTyped?.at ?? .distantPast) > Self.typingPause { remember() }
        lastTyped = (id, now)
        blocks[i].content.text = text
        touched()
    }

    public func setCell(_ text: String, row: Int, column: Int, of id: EditorBlock.ID) {
        guard let i = index(of: id), var rows = TextTable.rows(of: blocks[i].content.text), rows.indices.contains(row),
            rows[row].indices.contains(column)
        else { return }
        rows[row][column] = text
        setText(TextTable.text(of: rows), of: id)
    }

    private func setCursor(_ id: EditorBlock.ID, at place: Int, length: Int = 0) {
        selection = id
        cursor = Cursor(block: id, range: NSRange(location: place, length: length))
    }

    /// Whether there is a paragraph right before this one.
    public func canJoin(_ id: EditorBlock.ID) -> Bool {
        guard let i = index(of: id), i > 0 else { return false }
        return blocks[(i - 1)...i].allSatisfy { !$0.isBeingRead && !$0.content.isPicture }
    }

    /// Joins a paragraph with the one before it.
    public func join(_ id: EditorBlock.ID) {
        guard canJoin(id), let i = index(of: id) else { return }
        let first = blocks[i - 1], second = blocks[i]
        change {
            blocks[i - 1].content.text = first.content.text + " " + second.content.text
            blocks[i - 1].content.place.boxes += second.content.place.boxes.filter { !first.content.place.boxes.contains($0) }
            blocks.remove(at: i)
        }
        setCursor(first.id, at: first.plainText.utf16Length + 1)
    }

    /// Splits a paragraph at the cursor. False when one part would be empty.
    @discardableResult
    public func split(_ id: EditorBlock.ID, at place: Int) -> Bool {
        guard isEditable, let i = index(of: id), !blocks[i].isBeingRead else { return false }
        let text = blocks[i].content.text
        let first = StyledPiece.cut(text, from: 0, to: place).trimmed, second = StyledPiece.cut(text, from: place).trimmed
        guard !first.isEmpty, !second.isEmpty else { return false }
        let new = EditorBlock(TextBlock(text: second, place: blocks[i].content.place).withoutChapter)
        change {
            blocks[i].content.text = first
            blocks.insert(new, at: i + 1)
        }
        setCursor(new.id, at: 0)
        return true
    }

    /// Backspace at the start of a paragraph. False when there is nothing to do.
    public func backspaceAtStart(of id: EditorBlock.ID) -> Bool {
        guard isEditable, let i = index(of: id), i > 0 else { return false }
        if blocks[i].plainText.isEmpty {
            guard blocks.count(where: { !$0.content.isPicture }) > 1 else { return true }
            let before = blocks[i - 1]
            change { blocks.remove(at: i) }
            setCursor(before.id, at: before.plainText.utf16Length)
        } else {
            join(id)
        }
        return true
    }

    /// Return next to a line break starts a new paragraph.
    public func returnPressed(in id: EditorBlock.ID, at place: Int) -> Bool {
        guard let i = index(of: id) else { return false }
        let text = blocks[i].plainText as NSString
        let isBreak = { (p: Int) in p >= 0 && p < text.length && text.character(at: p) == 10 }
        return (isBreak(place - 1) || isBreak(place)) && split(id, at: place)
    }

    /// Moves the cursor to the paragraph before (-1) or after (1).
    public func moveCursor(from id: EditorBlock.ID, by step: Int) -> Bool {
        guard let i = index(of: id) else { return false }
        let others = step < 0 ? Array(blocks[..<i].reversed()) : Array(blocks[(i + 1)...])
        guard let next = others.first(where: { !$0.content.isPicture }) else { return false }
        setCursor(next.id, at: step < 0 ? next.plainText.utf16Length : 0)
        return true
    }

    public func move(_ id: EditorBlock.ID, by step: Int) {
        guard let i = index(of: id), blocks.indices.contains(i + step) else { return }
        change { blocks.insert(blocks.remove(at: i), at: i + step) }
    }

    public func toggleHeading(_ id: EditorBlock.ID) {
        guard let i = index(of: id), !blocks[i].content.isPicture else { return }
        change {
            blocks[i].content.isHeading.toggle()
            if !blocks[i].content.isHeading { blocks[i].content.place.chapter = nil }
        }
    }

    /// Begins a chapter with this paragraph, or takes the mark away.
    public func toggleChapter(_ id: EditorBlock.ID) {
        guard let i = index(of: id), !blocks[i].content.isPicture else { return }
        change {
            if blocks[i].content.place.chapter == nil {
                blocks[i].content.place.chapter = ChapterMark()
                blocks[i].content.isHeading = true
            } else {
                blocks[i].content.place.chapter = nil
            }
        }
        saveNow()
    }

    public var canMarkChapter: Bool { isEditable && index(of: selection).map { !blocks[$0].content.isPicture && !blocks[$0].isBeingRead } ?? false }

    public func toggleChapterAtSelection() {
        if canMarkChapter, let selection { toggleChapter(selection) }
    }

    public func remove(_ id: EditorBlock.ID) {
        guard let i = index(of: id) else { return }
        let isPicture = blocks[i].content.isPicture
        change {
            let old = blocks.remove(at: i)
            if !isPicture {  // several paragraphs can be in one box
                hidden += old.content.place.boxes.filter { box in !blocks.contains { $0.content.place.boxes.contains(box) } }
            }
            blocks = Self.withParagraph(blocks)
            selection = nil
        }
        notice = isPicture ? .pictureRemoved : .removed
    }

    /// Whether there is a block to remove: the selected one.
    public var canRemoveSelection: Bool { isEditable && index(of: selection).map { !blocks[$0].isEmpty && !blocks[$0].isBeingRead } ?? false }

    public func removeSelection() {
        if canRemoveSelection, let selection { remove(selection) }
    }

    /// Takes away a block that the model saw, but that has no text.
    public func removeFree(_ box: PageBox) {
        change {
            free.removeAll { $0.box == box }
            hidden.append(box)
        }
        notice = .removed
    }

    /// Removes all blocks, to draw them by hand or to write the text.
    public func clear() {
        takePictures()
        change {
            blocks = [EditorBlock()]
            (free, hidden, isCleared, selection) = ([], [], true, nil)
        }
        saveNow()
        library.setChecked(false, key, of: document)
        notice = .cleared
    }

    /// Selects a text that was searched for.
    public func select(_ what: String) {
        for block in blocks {
            let found = (block.plainText as NSString).range(of: what.composed, options: .literal)
            if found.location != NSNotFound { return setCursor(block.id, at: found.location, length: found.length) }
        }
    }

    // MARK: Drawn blocks

    /// Whether a new block hides an old one, whose text it then replaces.
    private static func isCovered(_ block: EditorBlock, by box: PageBox) -> Bool {
        let boxes = block.content.place.boxes
        // A picture inside a larger block stays: only a block drawn on the picture itself replaces it.
        if block.content.isPicture, box.share(in: boxes[0]) < 0.5 { return false }
        return !block.isBeingRead && !boxes.isEmpty && boxes.allSatisfy { $0.share(in: box) >= 0.7 }
    }

    /// After the last block that starts above it in the same column, or that is in a column further left.
    static func position(of box: PageBox, in blocks: [EditorBlock]) -> Int {
        let last = blocks.lastIndex { block in
            block.content.place.boxes.contains { old in
                old.x1 <= box.x0 + 10 || old.y0 <= box.y0 && min(old.x1, box.x1) > max(old.x0, box.x0)
            }
        }
        return last.map { $0 + 1 } ?? 0
    }

    /// Adds a picture that the model did not find.
    public func addPicture(_ box: PageBox) {
        guard box.isValid else { return }
        let new = EditorBlock(TextBlock(picture: box))
        change {
            blocks.insert(new, at: Self.position(of: box, in: blocks))
            selection = new.id
        }
    }

    /// Reads a part of the page that the user marked.
    public func draw(_ box: PageBox, label: String = "Text") {
        guard box.isValid, page?.again == nil else { return }
        saveNow()
        let new = EditorBlock(TextBlock(place: Placement(label: label, boxes: [box])), isBeingRead: true)
        remember()
        blocks.removeAll(where: \.isEmpty)
        free.removeAll { $0.box.share(in: box) >= 0.7 }
        blocks.insert(new, at: Self.position(of: box, in: blocks))
        selection = new.id
        Task {
            do {
                deliver(try await reading.readBlock(box, on: key, of: document), to: new, in: box)
            } catch {
                deliver(nil, to: new, in: box)
                notice = switch error as? ReaderError {
                case .outOfMemory: .memoryFull
                case .noModel: .noModel
                default: .blockFailed("\(error)")
                }
            }
        }
    }

    private func deliver(_ answer: BlockReading?, to block: EditorBlock, in box: PageBox) {
        takePictures()
        seen = page
        let texts = answer?.paragraphs ?? []
        let ids = texts.dropFirst().map { _ in UUID() }
        func filled(_ blocks: [EditorBlock]) -> [EditorBlock] {
            blocks.flatMap { old -> [EditorBlock] in
                guard old.id == block.id else { return [old] }
                guard let first = texts.first else { return [EditorBlock(old.content, id: old.id)] }
                return zip([first] + texts.dropFirst(), [old.id] + ids).map { EditorBlock(TextBlock(text: $0, place: old.content.place), id: $1) }
            }
        }
        for i in past.indices { past[i].blocks = filled(past[i].blocks) }
        for i in future.indices { future[i].blocks = filled(future[i].blocks) }
        guard blocks.contains(where: { $0.id == block.id }) else { return }  // removed meanwhile
        let replaced = texts.isEmpty ? [] : blocks.filter { Self.isCovered($0, by: box) }
        if !replaced.isEmpty {  // undo brings the older blocks back
            var before = snapshot
            before.blocks.removeAll { $0.id == block.id }
            past.append(before)
            future = []
        }
        blocks = filled(blocks.filter { old in !replaced.contains { $0.id == old.id } })
        lastTyped = nil
        if texts.isEmpty {
            if answer != nil { notice = .nothingInBlock }
            return
        }
        touched()
        if !replaced.isEmpty { notice = .replacedBlocks(replaced.count) } else if answer?.isDoubtful == true { notice = .doubtfulBlock }
    }
}
