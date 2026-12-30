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
        case nothingInBlock, doubtfulBlock, replacedBlocks(Int), removed, cleared, blockFailed(String), memoryFull, noModel
    }

    private struct Snapshot { var blocks: [EditorBlock], free: [LayoutBlock], isCleared: Bool, selection: EditorBlock.ID? }

    private static let historyLength = 200
    private static let typingPause = 1.2  // seconds
    private static let saveDelay = Duration.milliseconds(900)

    public let key: PageKey
    public let document: BookDocument
    public private(set) var blocks: [EditorBlock] = []
    /// Blocks that the model saw, but that no paragraph belongs to.
    public private(set) var free: [LayoutBlock] = []
    public private(set) var isCleared = false
    public private(set) var hasUnsavedChanges = false
    public var selection: EditorBlock.ID?
    public var cursor: Cursor?
    public var notice: Notice?

    private var past: [Snapshot] = []
    private var future: [Snapshot] = []
    @ObservationIgnored private var lastTyped: (id: EditorBlock.ID, at: Date)?
    @ObservationIgnored private var saving: Task<Void, Never>?
    @ObservationIgnored private var seen: Page?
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
        seen = page
        (past, future, lastTyped) = ([], [], nil)
        blocks = (page?.blocks ?? []).map { EditorBlock($0) }
        if blocks.isEmpty, let status = page?.status, status != .failed { blocks = [EditorBlock()] }
        isCleared = page?.isCleared ?? false
        free = page?.blocksWithoutText(besides: blocks.map(\.content)) ?? []
        (selection, cursor) = (nil, nil)
    }

    /// Call it when the page in the library may have changed: it was read again, or the places were found.
    public func pageChanged() {
        guard page != seen, !blocks.contains(where: \.isBeingRead) else { return }
        if hasUnsavedChanges, page?.again == nil, page?.read == seen?.read { saveNow() }
        guard let page else { return reload() }
        let fresh = page.blocks
        guard fresh.map(\.text) == blocks.map(\.content.text) else { return reload() }
        for i in blocks.indices { blocks[i].content.place = fresh[i].place }
        free = page.blocksWithoutText(besides: fresh)
        isCleared = page.isCleared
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
        hasUnsavedChanges = false
        library.saveBlocks(blocks.filter { !$0.isBeingRead }.map(\.content), isCleared: isCleared, key, of: document)
        seen = page
    }

    // MARK: Undo

    private var snapshot: Snapshot { Snapshot(blocks: blocks, free: free, isCleared: isCleared, selection: selection) }

    private func remember() {
        past.append(snapshot)
        if past.count > Self.historyLength { past.removeFirst() }
        future = []
        lastTyped = nil
    }

    private func change(_ body: () -> Void) {
        guard isEditable else { return }
        remember()
        body()
        touched()
    }

    private func show(_ snapshot: Snapshot) {
        (blocks, free, isCleared, selection) = (snapshot.blocks, snapshot.free, snapshot.isCleared, snapshot.selection)
        lastTyped = nil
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

    /// Joins a paragraph with the one before it.
    public func join(_ id: EditorBlock.ID) {
        guard let i = index(of: id), i > 0, !blocks[i].isBeingRead, !blocks[i - 1].isBeingRead else { return }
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
        let new = EditorBlock(TextBlock(text: second, place: blocks[i].content.place))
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
        guard let i = index(of: id), blocks.indices.contains(i + step) else { return false }
        setCursor(blocks[i + step].id, at: step < 0 ? blocks[i + step].plainText.utf16Length : 0)
        return true
    }

    public func move(_ id: EditorBlock.ID, by step: Int) {
        guard let i = index(of: id), blocks.indices.contains(i + step) else { return }
        change { blocks.insert(blocks.remove(at: i), at: i + step) }
    }

    public func toggleHeading(_ id: EditorBlock.ID) {
        guard let i = index(of: id) else { return }
        change { blocks[i].content.isHeading.toggle() }
    }

    public func remove(_ id: EditorBlock.ID) {
        guard let i = index(of: id) else { return }
        change {
            blocks.remove(at: i)
            if blocks.isEmpty { blocks = [EditorBlock()] }
            selection = nil
        }
        notice = .removed
    }

    /// Removes all blocks, to draw them by hand or to write the text.
    public func clear() {
        change {
            blocks = [EditorBlock()]
            (free, isCleared, selection) = ([], true, nil)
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
