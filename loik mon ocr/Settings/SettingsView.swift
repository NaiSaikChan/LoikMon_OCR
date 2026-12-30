import MonCore
import SwiftUI

struct SettingsView: View {
    enum Part: Hashable { case general, model, about }

    @Environment(\.words) private var words
    @State private var part = Part.general

    var body: some View {
        VStack(spacing: 0) {
            ChoiceBar(
                label: words[.settings],
                choices: [
                    .init(id: .general, title: words[.general], image: "gearshape"), .init(id: .model, title: words[.modelTitle], image: "cpu"),
                    .init(id: .about, title: words[.about], image: "info.circle"),
                ], selection: $part)
                .padding(.vertical, 12)
            Divider()
            switch part {
            case .general: GeneralSettings()
            case .model: ModelSettings()
            case .about: AboutView()
            }
        }
        .frame(width: 540, height: 480)
        .navigationTitle(words[.settings])  // for the list of windows
        .toolbar(removing: .title)  // macOS would draw it in its own font
    }
}
