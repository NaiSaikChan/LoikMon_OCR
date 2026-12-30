import MonCore
import SwiftUI

/// Gets the model at the first start.
struct ModelCard: View {
    @Environment(AppModel.self) private var model
    @Environment(\.words) private var words

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Label(words[.modelNeeded], systemImage: "arrow.down.circle.fill").appFont(.title3).bold()
            Text(words[.modelNeededWhy]).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
            if model.models.work == nil { ModelInstallButton().controlSize(.large) } else { ModelProgress() }
            if let problem = model.models.problem { ModelProblemText(problem: problem) }
        }
        .frame(maxWidth: 572, alignment: .leading)
        .padding(24)
        .background(.background, in: .rect(cornerRadius: 18))
        .overlay { RoundedRectangle(cornerRadius: 18).strokeBorder(.tint, lineWidth: 1.5) }
    }
}
