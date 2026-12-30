import AppKit
import MonCore
import SwiftUI

extension Color {
    init(_ color: ThemeColor) { self.init(.sRGB, red: color.red, green: color.green, blue: color.blue) }
}

extension ThemeColor {
    init?(_ color: Color) {
        guard let color = NSColor(color).usingColorSpace(.sRGB) else { return nil }
        self.init(red: color.redComponent, green: color.greenComponent, blue: color.blueComponent)
    }
}
