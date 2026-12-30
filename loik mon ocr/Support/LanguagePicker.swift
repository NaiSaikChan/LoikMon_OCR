import MonCore
import SwiftUI

/// Each language is written in its own letters, whatever the language of the screen is.
struct LanguagePicker: View {
    @Environment(AppModel.self) private var model
    @Environment(\.words) private var words

    var body: some View {
        @Bindable var model = model
        ChoiceBar(label: words[.language], choices: AppLanguage.allCases.map { .init(id: $0, title: $0.name) }, selection: $model.language)
            .font(AppFont.font(.body, .mon))
    }
}
