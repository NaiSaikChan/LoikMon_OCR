import MonCore
import SwiftUI

/// Chooses a font of the app or of this Mac.
struct FontPicker: View {
    @Binding var family: String
    @Environment(AppModel.self) private var model
    @Environment(\.words) private var words

    var body: some View {
        Picker(words[.font], selection: $family) {
            Section(words[.fontsOfApp]) {
                ForEach(BundledFont.allCases) { Text($0.title).tag($0.family) }
            }
            if !model.fonts.withMon.isEmpty {
                Section(words[.fontsOfMac]) {
                    ForEach(model.fonts.withMon, id: \.self) { Text($0).tag($0) }
                }
            }
            Section(words[.fontsOther]) {
                ForEach(model.fonts.others, id: \.self) { Text($0).tag($0) }
            }
            if !isListed { Text(family).tag(family) }  // it was removed from this Mac, or the list is not ready
        }
    }

    private var isListed: Bool {
        BundledFont.allCases.contains { $0.family == family } || model.fonts.withMon.contains(family) || model.fonts.others.contains(family)
    }
}
