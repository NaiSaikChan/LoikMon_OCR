import Foundation

/// A picture from a page, as it goes into a file.
public struct ExportPicture: Sendable {
    public let jpeg: Data
    /// In pixels.
    public let width: Int
    public let height: Int
    /// How wide it was on its page, from 0 to 1.
    public let share: Double

    public init(jpeg: Data, width: Int, height: Int, share: Double) {
        (self.jpeg, self.width, self.height, self.share) = (jpeg, width, height, share)
    }

    /// Width and height as on the printed page, when that is `sheet` wide, but no larger than this space.
    public func size(sheet: Double, width most: Double, height high: Double) -> (width: Double, height: Double) {
        let ratio = Double(height) / Double(width), wide = min(share * sheet, most, high / ratio)
        return (wide, wide * ratio)
    }
}
