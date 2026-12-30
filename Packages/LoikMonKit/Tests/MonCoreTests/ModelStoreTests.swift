import Foundation
import Testing
@testable import MonCore

private let site = ProcessInfo.processInfo.environment["LOIKMON_SITE"].flatMap { URL(string: $0) }

/// These need `Tests/model_server.py`; see there.
@MainActor @Suite("Model update", .enabled(if: site != nil))
struct ModelStoreTests {
    private let folder = FileManager.default.temporaryDirectory.appending(path: "loikmon-models-\(UUID().uuidString)")

    private func store(_ repository: String) throws -> ModelStore {
        let site = try #require(site)
        return ModelStore(folder: folder, catalog: ModelCatalog(site: site, repository: "\(repository)/model")) { config in
            if try !String(contentsOf: config, encoding: .utf8).contains("qwen3_5") { throw ReaderError.unknownModel("other") }
        } convert: { source, target in
            try FileManager.default.copyItem(at: source, to: target)
        }
    }

    private func install(_ store: ModelStore) async throws {
        store.install()
        repeat { try await Task.sleep(for: .milliseconds(20)) } while store.work != nil
    }

    @Test("Goes on after a break, checks, installs, and is found again")
    func installs() async throws {
        defer { try? FileManager.default.removeItem(at: folder) }
        let store = try store("good\(UUID().uuidString.prefix(6))")
        try await install(store)
        #expect(store.problem == .offline && store.current == nil && store.available?.name == "v10")
        var changes = 0
        store.onChange = { changes += 1 }
        try await install(store)
        #expect(store.problem == nil && store.current?.name == "v10" && store.available == nil && changes == 1)
        let weights = try #require(store.currentFolder).appending(path: "model.safetensors")
        #expect(try ModelStore.sha256(of: weights) == store.current?.weights)
        #expect(!FileManager.default.fileExists(atPath: folder.appending(path: "download").path))
        await store.lookForUpdate()
        #expect(store.available == nil && store.checked != nil)

        let again = try self.store("good")
        #expect(again.current == store.current)
        try FileManager.default.removeItem(at: weights)
        #expect(try self.store("good").current == nil)
    }

    @Test("A damaged file or a model for a newer app is refused")
    func refuses() async throws {
        defer { try? FileManager.default.removeItem(at: folder) }
        let damaged = try store("damaged\(UUID().uuidString.prefix(6))")
        try await install(damaged)
        try await install(damaged)
        #expect(damaged.problem == .damaged && damaged.current == nil)
        let unknown = try store("unknown\(UUID().uuidString.prefix(6))")
        try await install(unknown)
        #expect(unknown.problem == .needsNewApp && unknown.current == nil)
    }
}
