import Foundation

/// The color of buttons and selections that the user chose. Each part is from 0 to 1, in sRGB.
public struct ThemeColor: Hashable, Sendable {
    public var red: Double
    public var green: Double
    public var blue: Double

    public init(red: Double, green: Double, blue: Double) {
        func limit(_ value: Double) -> Double { min(1, max(0, value)) }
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

    /// The same color, dark enough for white letters on it, and in a dark window bright enough to be seen: 3:1 for both.
    public func readable(isDark: Bool) -> ThemeColor {
        let darkest = 0.14, brightest = 0.29, now = luminance
        if now > brightest { return mapped { $0 * brightest / now } }
        guard isDark, now < darkest else { return self }
        let white = (darkest - now) / (1 - now)
        return mapped { $0 + (1 - $0) * white }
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
