import MonCore
import SwiftUI

extension EnvironmentValues {
    /// The words of the screen, in the language that the user chose.
    @Entry var words = Words(.english)
}

extension View {
    /// Shows this view and everything in it in one language.
    func appLanguage(_ language: AppLanguage) -> some View {
        environment(\.words, Words(language))
            .environment(\.locale, Locale(identifier: language == .english ? "en" : "my"))
            .modifier(AppFontModifier(style: .body))
    }

    /// A text style that also fits Mon and Burmese letters.
    func appFont(_ style: Font.TextStyle) -> some View { modifier(AppFontModifier(style: style)) }
}
