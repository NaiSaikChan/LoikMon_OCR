import MonCore
import SwiftUI

struct GeneralSettings: View {
    @Environment(AppModel.self) private var model
    @Environment(\.words) private var words

    var body: some View {
        @Bindable var model = model
        Form {
            Picker(words[.language], selection: $model.language) {
                ForEach(AppLanguage.allCases) { Text($0.name).tag($0) }
            }
            FontPicker(family: $model.textFont)
            Slider(value: $model.textSize, in: AppModel.textSizes, step: 1) {
                Text(words[.textSize])
            } minimumValueLabel: {
                Image(systemName: "textformat.size.smaller").accessibilityHidden(true)
            } maximumValueLabel: {
                Image(systemName: "textformat.size.larger").accessibilityHidden(true)
            }
            Text("လိက်မန် ဘာသာမန် Mon 123")
                .font(Font(MonFont(family: model.textFont).face(size: model.textSize).font))
                .frame(maxWidth: .infinity, minHeight: 80)
                .accessibilityHidden(true)
            if !MonFont(family: model.textFont).hasMon { Text(words[.fontNoMon]).appFont(.callout).foregroundStyle(.gold) }
        }
        .formStyle(.grouped)
    }
}
