import Foundation

/// A PDF or picture that belongs to a document. The library keeps its own copy.
public struct SourceFile: Codable, Equatable, Identifiable, Sendable {
    public enum Kind: String, Codable, Sendable { case pdf, image }

    public let id: Int
    /// The name the user's file had.
    public var name: String
    public let kind: Kind
    /// The name of the copy in the folder of the document.
    public let copy: String
    public let pageCount: Int
    /// The pages to read, such as "1-30,45". Empty means all.
    public var chosen = ""
    /// Degrees clockwise by which pages are turned.
    public var turns: [Int: Int] = [:]

    public var chosenPages: [Int] { PageRange.pages(in: chosen, of: pageCount) ?? [] }
    public var keys: [PageKey] { chosenPages.map { PageKey(file: id, page: $0) } }
}
