import Foundation

/// A model that can be downloaded.
public struct PublishedModel: Codable, Equatable, Sendable {
    public struct File: Codable, Equatable, Sendable {
        public let name: String
        public let size: Int
        /// Only large files have one.
        public let sha256: String?
    }

    /// Such as "v5".
    public let name: String
    public let commit: String
    public let files: [File]

    public static let fileNames = ["config.json", "tokenizer.json", "model.safetensors"]
    public var size: Int { files.reduce(0) { $0 + $1.size } }
    /// The weights tell models apart: a changed description of the same model is no update.
    public var weights: String { files.first { $0.name == "model.safetensors" }?.sha256 ?? commit }
}
