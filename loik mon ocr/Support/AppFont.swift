import CoreText
import Foundation
import MonCore
import SwiftUI

/// The font of buttons and menus: Pyidaungsu, which has all Mon letters. The text of books has a font of its own, see `MonFont`.
enum AppFont {
    static let family = BundledFont.pyidaungsu.family

    static func register() {
        CTFontManagerRegisterFontURLs(BundledFont.files as CFArray, .process, true, nil)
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
