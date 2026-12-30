import MonCore
import SwiftUI

struct SettingsView: View {
    @Environment(\.words) private var words

    var body: some View {
        TabView {
            Tab(words[.general], systemImage: "gearshape") { GeneralSettings() }
            Tab(words[.modelTitle], systemImage: "cpu") { ModelSettings() }
            Tab(words[.about], systemImage: "info.circle") { AboutView() }
        }
        .frame(width: 520, height: 430)
    }
}
