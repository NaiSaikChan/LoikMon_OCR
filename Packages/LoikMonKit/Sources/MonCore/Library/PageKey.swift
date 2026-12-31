import Foundation

/// A page of a document: which file, and which page of it. It stays the same when more pages are chosen later.
public struct PageKey: Hashable, Codable, Sendable, CustomStringConvertible {
    public let file: Int
    public let page: Int

    public init(file: Int, page: Int) { (self.file, self.page) = (file, page) }

    /// Reads "3-0012". It is also the name of the file that keeps the page.
    public init?(_ text: String) {
        let parts = text.split(separator: "-").compactMap { Int($0) }
        guard parts.count == 2 else { return nil }
        self.init(file: parts[0], page: parts[1])
    }

    public init(from decoder: any Decoder) throws {
        let container = try decoder.singleValueContainer()
        guard let key = PageKey(try container.decode(String.self)) else {
            throw DecodingError.dataCorruptedError(in: container, debugDescription: "Not a page")
        }
        self = key
    }

    public func encode(to encoder: any Encoder) throws {
        var container = encoder.singleValueContainer()
        try container.encode(description)
    }

    public var description: String {
        let number = String(page)
        return "\(file)-\(String(repeating: "0", count: max(0, 4 - number.count)))\(number)"
    }
}
