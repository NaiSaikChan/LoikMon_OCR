import MonCore
import SwiftUI

/// The model that is installed, and newer or older ones.
struct ModelSettings: View {
    @Environment(AppModel.self) private var model
    @Environment(\.words) private var words

    private var models: ModelStore { model.models }

    var body: some View {
        @Bindable var model = model
        Form {
            Section {
                if let current = models.current {
                    LabeledContent(current.name) { Text(words[.modelInstalled, words.date(current.installed)]) }
                } else {
                    Text(words[.modelNone])
                }
                if models.work != nil {
                    ModelProgress()
                } else if let new = models.available {
                    VStack(alignment: .leading, spacing: 8) {
                        Text(words[.modelUpdate, new.name]).fontWeight(.medium)
                        Text(words[.modelUpdateWhy]).appFont(.callout).foregroundStyle(.secondary)
                        ModelInstallButton()
                    }
                } else if models.current == nil {
                    ModelInstallButton()
                } else {
                    LabeledContent {
                        Button(words[.modelLook]) { Task { await models.lookForUpdate() } }
                    } label: {
                        if models.checked != nil, models.problem == nil { Label(words[.modelNewest], systemImage: "checkmark.circle.fill").foregroundStyle(.leaf) }
                    }
                }
                if let problem = models.problem { ModelProblemText(problem: problem) }
            }
            Toggle(words[.modelAutomatic], isOn: $model.looksForModels)
            if let previous = models.previous {
                Section {
                    Button(words[.modelBack, previous.name]) { Task { await models.goBack() } }.disabled(models.work != nil)
                } footer: {
                    Text(words[.modelBackWhy]).appFont(.callout).foregroundStyle(.secondary)
                }
            }
        }
        .formStyle(.grouped)
    }
}
