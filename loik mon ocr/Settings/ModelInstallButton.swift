import MonCore
import SwiftUI

/// Downloads the model, or the newest one.
struct ModelInstallButton: View {
    @Environment(AppModel.self) private var model
    @Environment(\.words) private var words

    var body: some View {
        Button(words[model.models.current == nil ? .modelDownload : .modelUpdateButton], systemImage: "arrow.down.circle", action: model.models.install)
            .buttonStyle(.borderedProminent)
            .disabled(model.models.work != nil)
    }
}
