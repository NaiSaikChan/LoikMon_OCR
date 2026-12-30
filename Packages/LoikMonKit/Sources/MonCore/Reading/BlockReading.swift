import Foundation

/// What was read in a block that the user drew.
public struct BlockReading: Sendable, Equatable {
    public let paragraphs: [String]
    /// The text repeats itself or is too long, so it is probably wrong.
    public let isDoubtful: Bool
}
