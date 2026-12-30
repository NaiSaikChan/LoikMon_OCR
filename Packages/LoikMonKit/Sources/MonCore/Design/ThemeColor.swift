import Foundation

/// The color of buttons and selections that the user chose. Each part is from 0 to 1, in sRGB.
public struct ThemeColor: Hashable, Sendable {
    public var red: Double
    public var green: Double
    public var blue: Double

    public init(red: Double, green: Double, blue: Double) {
        // In the steps of the hex form: the color picker gives a color back that is a tiny bit different.
        func limit(_ value: Double) -> Double { (min(1, max(0, value)) * 255).rounded() / 255 }
        (self.red, self.green, self.blue) = (limit(red), limit(green), limit(blue))
    }

    /// From "1D4E89".
    public init?(hex: String) {
        guard hex.count == 6, let value = UInt32(hex, radix: 16) else { return nil }
        self.init(red: Double(value >> 16) / 255, green: Double(value >> 8 & 0xFF) / 255, blue: Double(value & 0xFF) / 255)
    }

    public var hex: String {
        [red, green, blue].map { part in
            let digits = String(Int((part * 255).rounded()), radix: 16, uppercase: true)
            return digits.count == 1 ? "0" + digits : digits
        }.joined()
    }

    /// Colors to choose from. The color of the app itself comes before them.
    public static let choices = ["1D4E89", "0F6B73", "17694A", "8A5300", "B4481E", "5B3A8C", "A3246B", "4A4F57"].compactMap(ThemeColor.init(hex:))

    /// How bright it looks, from 0 to 1 (WCAG).
    var luminance: Double { 0.2126 * Self.linear(red) + 0.7152 * Self.linear(green) + 0.0722 * Self.linear(blue) }

    /// The same color, readable as letters in the window and as a button with white letters. Letters in this color have a
    /// contrast of 4.5:1. White ones on it have that in a light window, and 3:1 in a dark one, where both cannot be had.
    public func readable(isDark: Bool) -> ThemeColor {
        let darkest = 0.24, brightest = isDark ? 0.29 : 0.18, now = luminance
        if now > brightest { return mapped { $0 * brightest / now } }
        guard isDark, now < darkest else { return self }
        // Brighter first, and white only when that is not enough: green stays green.
        let most = [red, green, blue].map(Self.linear).max() ?? 0
        let bright = most > 0 ? mapped { $0 * min(darkest / now, 1 / most) } : self
        let white = max(0, (darkest - bright.luminance) / (1 - bright.luminance))
        return bright.mapped { $0 + (1 - $0) * white }
    }

    private func mapped(_ change: (Double) -> Double) -> ThemeColor {
        func part(_ value: Double) -> Double {
            let light = change(Self.linear(value))
            return light <= 0.0031308 ? light * 12.92 : 1.055 * pow(light, 1 / 2.4) - 0.055
        }
        return ThemeColor(red: part(red), green: part(green), blue: part(blue))
    }

    private static func linear(_ value: Double) -> Double { value <= 0.04045 ? value / 12.92 : pow((value + 0.055) / 1.055, 2.4) }
}
