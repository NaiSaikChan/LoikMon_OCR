import CoreText
import Foundation
import MonCore
import SwiftUI

/// Pyidaungsu, which has all Mon letters. It comes with the app, because macOS fonts do not stack all of them correctly.
enum AppFont {
    static let family = ExportFonts.family

    static func register() {
        CTFontManagerRegisterFontURLs([ExportFonts.main, ExportFonts.spare, ExportFonts.spareBold] as CFArray, .process, true, nil)
    }

    /// The size of a text style on macOS, a little larger: Mon letters have signs above and below.
    static func size(_ style: Font.TextStyle) -> Double {
        switch style {
        case .largeTitle: 27
        case .title: 22
        case .title2: 18
        case .title3: 16
        case .headline: 14
        case .callout, .subheadline: 12.5
        case .footnote, .caption, .caption2: 11.5
        default: 13.5
        }
    }

    static func font(_ style: Font.TextStyle, _ language: AppLanguage) -> Font {
        language == .english ? .system(style) : .custom(family, size: size(style), relativeTo: style)
    }
}
