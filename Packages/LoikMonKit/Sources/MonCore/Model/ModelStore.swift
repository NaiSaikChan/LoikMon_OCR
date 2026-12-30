import Foundation
import Observation
#if canImport(CryptoKit)
    import CryptoKit
#endif

/// Keeps the model up to date without a new version of the app.
///
/// A new model is downloaded beside the old one, compared with its published checksum, and made ready for this Mac. Only
/// then does it take the place of the old one, which stays on the disk to go back to.
@MainActor @Observable
public final class ModelStore {
    public enum Work: Equatable, Sendable {
        case checking
        /// From 0 to 1.
        case downloading(Double)
        case preparing
    }

    private struct State: Codable {
        var current: InstalledModel?
        var previous: InstalledModel?
        var checked: Date?
    }

    public private(set) var current: InstalledModel?
    public private(set) var previous: InstalledModel?
    /// When this Mac last asked for a new model.
    public private(set) var checked: Date?
    /// A model that is newer than the installed one.
    public private(set) var available: PublishedModel?
    public private(set) var work: Work?
    public var problem: ModelProblem?
    /// Called when another model is in use from now on.
    @ObservationIgnored public var onChange: (@MainActor () async -> Void)?

    private let folder: URL
    private let catalog: ModelCatalog
    private let check: @Sendable (URL) throws -> Void
    private let convert: @Sendable (URL, URL) throws -> Void
    @ObservationIgnored private var task: Task<Void, Never>?

    /// - Parameters:
    ///   - check: Throws `ReaderError.unknownModel` when the app cannot use the model with this `config.json`.
    ///   - convert: Makes the downloaded model (first folder) ready for this Mac (second folder).
    public init(folder: URL, catalog: ModelCatalog = .published, check: @escaping @Sendable (URL) throws -> Void, convert: @escaping @Sendable (URL, URL) throws -> Void) {
        (self.folder, self.catalog, self.check, self.convert) = (folder, catalog, check, convert)
        guard let data = try? Data(contentsOf: folder.appending(path: "models.json")), let state = try? JSONDecoder().decode(State.self, from: data) else { return }
        (current, previous, checked) = (state.current, state.previous, state.checked)
        if let model = current, !isWhole(model) { current = nil }
        if let model = previous, !isWhole(model) { previous = nil }
    }

    public var currentFolder: URL? { current.map(folder(of:)) }
    private func folder(of model: InstalledModel) -> URL { folder.appending(path: model.id) }
    private var downloads: URL { folder.appending(path: "download") }

    private func isWhole(_ model: InstalledModel) -> Bool {
        PublishedModel.fileNames.allSatisfy { FileManager.default.fileExists(atPath: folder(of: model).appending(path: $0).path) }
    }

    private func save() throws {
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        let state = State(current: current, previous: previous, checked: checked)
        try JSONEncoder().encode(state).write(to: folder.appending(path: "models.json"), options: .atomic)
    }

    // MARK: Asking

    /// Looks for a new model. Without `isAsked`, a failure is not shown: the Mac may be offline.
    public func lookForUpdate(isAsked: Bool = true) async {
        guard work == nil else { return }
        work = .checking
        defer { work = nil }
        if isAsked { problem = nil }
        do {
            let newest = try await catalog.newest()
            available = newest.weights == current?.weights ? nil : newest
            checked = .now
            try? save()
        } catch {
            if isAsked { problem = ModelProblem(error) }
        }
    }

    /// Once a day is enough.
    public func lookForUpdateIfDue(now: Date = .now) async {
        guard current != nil, checked.map({ now.timeIntervalSince($0) > 86_400 }) ?? true else { return }
        await lookForUpdate(isAsked: false)
    }

    // MARK: Installing

    /// Downloads and installs the newest model.
    public func install() {
        guard work == nil, task == nil else { return }
        problem = nil
        task = Task {
            defer { (work, task) = (nil, nil) }
            do {
                work = .checking
                let model = try await catalog.newest()
                if model.weights == current?.weights {
                    available = nil
                    return
                }
                available = model
                try await install(model)
            } catch {
                if !Task.isCancelled { problem = ModelProblem(error) }
            }
        }
    }

    public func cancel() { task?.cancel() }

    private func install(_ model: PublishedModel) async throws {
        let files = FileManager.default, source = downloads.appending(path: String(model.weights.prefix(16)))
        // What is left of a download of another model.
        for old in (try? files.contentsOfDirectory(at: downloads, includingPropertiesForKeys: nil)) ?? [] where old.lastPathComponent != source.lastPathComponent {
            try? files.removeItem(at: old)
        }
        try files.createDirectory(at: source, withIntermediateDirectories: true)
        try checkSpace(for: model)

        work = .downloading(0)
        var before = 0
        for file in model.files.sorted(by: { $0.size < $1.size }) {
            let target = source.appending(path: file.name)
            let size = (try? files.attributesOfItem(atPath: target.path)[.size] as? Int) ?? -1
            if size != file.size || file.size == 0 {
                let total = Double(max(1, model.size)), done = before
                try await FileDownload.load(catalog.address(of: file.name, in: model), to: target, size: file.size) { bytes in
                    Task { @MainActor in
                        if case .downloading = self.work { self.work = .downloading(min(1, Double(done + bytes) / total)) }
                    }
                }
            }
            if file.name == "config.json" { try check(target) }  // before the large file
            before += file.size
        }

        work = .preparing
        let new = InstalledModel(id: UUID().uuidString, name: model.name, weights: model.weights, installed: .now)
        let target = folder(of: new)
        do {
            try await Self.prepare(model, from: source, to: target, convert)
        } catch {
            try? files.removeItem(at: target)
            if case ModelProblem.damaged = error { try? files.removeItem(at: source) }
            throw error
        }
        try Task.checkCancellation()
        let old = previous
        (previous, current, available) = (current, new, nil)
        try save()
        await onChange?()
        if let old { try? files.removeItem(at: folder(of: old)) }
        try? files.removeItem(at: downloads)
    }

    @concurrent
    private nonisolated static func prepare(_ model: PublishedModel, from source: URL, to target: URL, _ convert: @Sendable (URL, URL) throws -> Void) async throws {
        for file in model.files {
            if let expected = file.sha256, try sha256(of: source.appending(path: file.name)) != expected { throw ModelProblem.damaged }
        }
        try convert(source, target)
    }

    private func checkSpace(for model: PublishedModel) throws {
        #if canImport(Darwin)
            // The download and the finished model are both on the disk for a moment.
            let needed = model.size * 17 / 10
            let free = try folder.resourceValues(forKeys: [.volumeAvailableCapacityForImportantUsageKey]).volumeAvailableCapacityForImportantUsage ?? .max
            if free < needed { throw ModelProblem.diskFull(needed - Int(free)) }
        #endif
    }

    nonisolated static func sha256(of url: URL) throws -> String {
        #if canImport(CryptoKit)
            let handle = try FileHandle(forReadingFrom: url)
            defer { try? handle.close() }
            var hash = SHA256()
            while try autoreleasepool(invoking: {
                guard let data = try handle.read(upToCount: 8 << 20), !data.isEmpty else { return false }
                hash.update(data: data)
                return true
            }) {}
            return hash.finalize().map { String($0 >> 4, radix: 16) + String($0 & 15, radix: 16) }.joined()
        #else  // tests on Linux
            let process = Process(), pipe = Pipe()
            process.executableURL = URL(filePath: "/usr/bin/sha256sum")
            process.arguments = [url.path]
            process.standardOutput = pipe
            try process.run()
            return String(decoding: pipe.fileHandleForReading.readDataToEndOfFile().prefix(64), as: UTF8.self)
        #endif
    }

    /// Back to the model before.
    public func goBack() async {
        guard work == nil, let old = previous else { return }
        (previous, current) = (current, old)
        do { try save() } catch { problem = ModelProblem(error) }
        await onChange?()
    }
}
