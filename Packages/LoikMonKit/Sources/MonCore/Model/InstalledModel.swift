import Foundation

/// A model on this Mac, ready to read.
public struct InstalledModel: Codable, Equatable, Identifiable, Sendable {
    /// Also the name of its folder.
    public let id: String
    public let name: String
    /// The SHA-256 of the weights that were published.
    public let weights: String
    public let installed: Date
}
