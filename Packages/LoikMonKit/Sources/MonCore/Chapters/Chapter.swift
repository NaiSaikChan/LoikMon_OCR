import Foundation

/// A chapter of a document, and where it begins.
public struct Chapter: Identifiable, Equatable, Sendable {
    public struct ID: Hashable, Sendable {
        public let key: PageKey
        /// The number of the block on its page.
        public let block: Int
    }

    public let id: ID
    public let title: String
    public let level: Int
}
