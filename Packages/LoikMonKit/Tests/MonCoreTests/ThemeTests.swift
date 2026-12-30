import Testing
@testable import MonCore

@Suite("Theme color")
struct ThemeTests {
    @Test("Any color can carry white letters and is seen in a dark window", arguments: ["FFFF00", "FFFFFF", "000000", "0000FF", "8A1538", "00FF7F", "17694A"])
    func readable(hex: String) throws {
        let color = try #require(ThemeColor(hex: hex))
        #expect(color.hex == hex)
        for isDark in [false, true] {
            let shown = color.readable(isDark: isDark).luminance
            #expect(1.05 / (shown + 0.05) >= (isDark ? 3 : 4.5))
            #expect(!isDark || (shown + 0.05) / 0.062 >= 4.5)
        }
    }

    @Test("A dark green gets brighter in a dark window, not gray")
    func hue() throws {
        let shown = try #require(ThemeColor(hex: "17694A")).readable(isDark: true)
        #expect(shown.red < 0.25 && shown.green > 0.55)
    }

    @Test func choices() {
        #expect(ThemeColor(red: 0.1137255, green: 0.3058823, blue: 0.5372550) == ThemeColor(hex: "1D4E89"))
        #expect(ThemeColor.choices.count == 8 && ThemeColor(hex: "xyz") == nil && ThemeColor(hex: "GGGGGG") == nil)
        #expect(ThemeColor.choices.allSatisfy { $0.readable(isDark: false) == $0 })
    }
}
