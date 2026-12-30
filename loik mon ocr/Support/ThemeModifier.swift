import MonCore
import SwiftUI

extension EnvironmentValues {
    /// The color of buttons and selections, for places that need a color and not a style.
    @Entry var theme = Color.accentColor
}

/// Colors a window and everything in it. Without a chosen color it has the one of the app.
struct ThemeModifier: ViewModifier {
    let color: ThemeColor?
    @Environment(\.colorScheme) private var scheme

    func body(content: Content) -> some View {
        let shown = color.map { Color($0.readable(isDark: scheme == .dark)) } ?? .accentColor
        content.tint(shown).environment(\.theme, shown)
    }
}

extension View {
    func appTheme(_ color: ThemeColor?) -> some View { modifier(ThemeModifier(color: color)) }
}
