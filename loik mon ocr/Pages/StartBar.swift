import MonCore
import SwiftUI

/// How many pages are to be read, how long it takes, and the button to start.
struct StartBar: View {
    let document: BookDocument
    let isReady: Bool
    @Environment(AppModel.self) private var model
    @Environment(\.words) private var words

    private var count: Int { document.waiting.count }

    var body: some View {
        HStack(spacing: 16) {
            VStack(alignment: .leading, spacing: 2) {
                if !isReady {
                    Text(words[.rangeNone])
                } else {
                    Text(words[.toRead, count]).fontWeight(.medium)
                    Text(details).appFont(.callout).foregroundStyle(.secondary)
                }
            }
            Spacer()
            if model.models.current == nil {
                if model.models.work == nil { ModelInstallButton() } else { ModelProgress().frame(width: 280) }
            }
            if document.readCount > 0 {
                Button(words[.toEditor], systemImage: "text.viewfinder") { model.step = .check }
            }
            if count > 0, document.info.state != .queued {
                Button(words[.start], systemImage: "play.fill") { model.startReading(document) }
                    .buttonStyle(.borderedProminent)
                    .disabled(!isReady || model.models.current == nil)
                    .keyboardShortcut(.defaultAction)
            }
        }
        .controlSize(.large)
        .padding(.horizontal, 22)
        .padding(.vertical, 12)
        .background(.bar)
    }

    private var details: String {
        [
            count > 0 ? words[.aboutTime, words.duration(Double(count) * model.reading.secondsPerPage)] : nil,
            document.readCount > 0 ? words[.already, document.readCount] : nil,
        ].compactMap(\.self).joined(separator: " · ")
    }
}
