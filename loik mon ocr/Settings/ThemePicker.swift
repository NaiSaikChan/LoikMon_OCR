import MonCore
import SwiftUI

/// The color of buttons and selections: the one of the app, some others, or any color.
struct ThemePicker: View {
    @Binding var color: ThemeColor?
    @Environment(\.words) private var words
    @State private var own = Color.accentColor

    var body: some View {
        LabeledContent(words[.themeColor]) {
            HStack(spacing: 7) {
                ThemeSwatch(color: Color("AccentColor"), label: words[.themeUsual], isChosen: color == nil) { color = nil }
                ForEach(ThemeColor.choices, id: \.self) { choice in
                    ThemeSwatch(color: Color(choice), label: choice.hex, isChosen: color == choice) { color = choice }
                }
                ColorPicker(words[.themeOwn], selection: $own, supportsOpacity: false)
                    .labelsHidden()
                    .hint(words[.themeOwn])
            }
        }
        .onAppear { if let color { own = Color(color) } }
        .onChange(of: own) { _, new in
            guard let new = ThemeColor(new), new != color else { return }
            color = new
        }
        .onChange(of: color) { _, new in
            if let new, ThemeColor(own) != new { own = Color(new) }
        }
    }
}
