import MonCore
import SwiftUI

struct AppFontModifier: ViewModifier {
    let style: Font.TextStyle
    @Environment(\.words) private var words

    func body(content: Content) -> some View { content.font(AppFont.font(style, words.language)) }
}
