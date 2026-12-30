import MonCore
import SwiftUI

/// How far the download is.
struct ModelProgress: View {
    @Environment(AppModel.self) private var model
    @Environment(\.words) private var words

    var body: some View {
        if let work = model.models.work {
            HStack(spacing: 10) {
                VStack(alignment: .leading, spacing: 5) {
                    switch work {
                    case .checking:
                        Text(words[.modelLooking])
                        ProgressView().progressViewStyle(.linear)
                    case .downloading(let part):
                        Text(words[.modelDownloading, Int(part * 100)]).monospacedDigit()
                        ProgressView(value: part)
                    case .preparing:
                        Text(words[.modelPreparing])
                        ProgressView().progressViewStyle(.linear)
                    }
                }
                .appFont(.callout)
                if case .downloading = work {
                    Button(words[.cancel], systemImage: "xmark.circle.fill", action: model.models.cancel).labelStyle(.iconOnly).buttonStyle(.borderless)
                }
            }
        }
    }
}
