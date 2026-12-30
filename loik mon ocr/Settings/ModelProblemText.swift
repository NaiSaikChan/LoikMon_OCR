import MonCore
import SwiftUI

struct ModelProblemText: View {
    let problem: ModelProblem
    @Environment(\.words) private var words

    var body: some View {
        Label(text, systemImage: "exclamationmark.triangle.fill")
            .appFont(.callout)
            .foregroundStyle(.gold)
            .fixedSize(horizontal: false, vertical: true)
    }

    private var text: String {
        switch problem {
        case .offline: words[.modelOffline]
        case .server(let code): words[.modelServer, "\(code)"]
        case .notComplete: words[.modelServer, "–"]
        case .damaged: words[.modelDamaged]
        case .diskFull: words[.modelDiskFull]
        case .needsNewApp: words[.modelNeedsApp]
        case .other(let details): words[.unknown, details]
        }
    }
}
