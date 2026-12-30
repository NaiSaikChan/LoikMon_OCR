import Foundation

/// The part of a page between header and footer, as shares of its height.
public struct PageBody: Codable, Hashable, Sendable {
    public var top: Double
    public var bottom: Double

    public init(top: Double, bottom: Double) { (self.top, self.bottom) = (top, bottom) }

    public static let whole = PageBody(top: 0, bottom: 1)
}
