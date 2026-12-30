import Foundation
import MLX
import MonCore

/// Reads pictures with MLX, Apple's library for the GPU of a Mac.
public actor MLXPageReader: PageReader {
    private let folder: @Sendable () async -> URL?
    private var model: MonModel?

    /// - Parameters:
    ///   - spare: Bytes that MLX may keep for the next step instead of giving them back.
    ///   - folder: Where the installed model is, or nil when there is none.
    public init(spare: Int, folder: @escaping @Sendable () async -> URL?) {
        self.folder = folder
        Memory.cacheLimit = spare
    }

    public func open() async throws { _ = try await opened() }

    private func opened() async throws -> MonModel {
        if let model { return model }
        guard let folder = await folder() else { throw ReaderError.noModel }
        if let model { return model }  // opened by another call meanwhile
        for name in ModelFiles.names where !FileManager.default.fileExists(atPath: folder.appending(path: name).path(percentEncoded: false)) {
            throw ReaderError.damagedModel(name)
        }
        let new = try Self.explained { try MonModel(folder: folder) }
        model = new
        return new
    }

    public func read(_ images: [RGBImage], _ question: ModelQuestion) async throws -> [ModelReply] {
        guard !images.isEmpty else { return [] }
        let model = try await opened()
        defer { Memory.clearCache() }
        return try Self.explained { try model.read(images, question) }
    }

    public func close() {
        model = nil
        Memory.clearCache()
    }

    /// MLX ends the app at an error unless it is caught here. A full memory gets its own error.
    private static func explained<T>(_ work: () throws -> T) throws -> T {
        do {
            return try withError { try work() }
        } catch {
            let text = "\(error)".lowercased()
            if ["out of memory", "insufficient memory", "attempting to allocate"].contains(where: text.contains) { throw ReaderError.outOfMemory }
            throw error
        }
    }

    /// The most memory that MLX has used since the last call, in bytes.
    public func peakMemory() -> Int {
        defer { Memory.peakMemory = 0 }
        return Memory.peakMemory
    }
}
