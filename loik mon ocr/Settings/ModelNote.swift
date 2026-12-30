import MonCore
import SwiftUI

/// A line in the list of documents when a model is missing, new, or on its way.
struct ModelNote: View {
    @Environment(AppModel.self) private var model
    @Environment(\.words) private var words

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            if model.models.work != nil {
                ModelProgress()
            } else {
                Text(title).appFont(.callout).fontWeight(.medium).fixedSize(horizontal: false, vertical: true)
                ModelInstallButton().controlSize(.small)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(10)
        .background(.tint.opacity(0.09), in: .rect(cornerRadius: 10))
    }

    private var title: String {
        if model.models.current != nil, let new = model.models.available { words[.modelUpdate, new.name] } else { words[.modelNone] }
    }
}
