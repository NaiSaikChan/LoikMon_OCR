import MonCore
import SwiftUI

/// Tells how far the reading is, and lets the user pause and continue it.
struct ReadingBanner: View {
    let document: BookDocument
    @Environment(AppModel.self) private var model
    @Environment(\.words) private var words

    private var isReading: Bool { model.reading.documentID == document.id }

    var body: some View {
        if document.info.state != .done && !(document.info.state == .new && document.waiting.isEmpty) {
            HStack(spacing: 14) {
                icon
                VStack(alignment: .leading, spacing: 4) {
                    Text(line).fontWeight(.medium)
                    if let more { Text(more).appFont(.callout).foregroundStyle(.secondary).lineLimit(3).textSelection(.enabled) }
                    if document.info.state == .queued {
                        ProgressView(value: Double(document.readCount), total: Double(max(1, document.keys.count)))
                            .accessibilityLabel(line)
                    }
                }
                Spacer(minLength: 0)
                if document.info.state == .queued {
                    Button(words[.pause], systemImage: "pause.fill") { model.reading.pause(document) }
                } else if document.info.problem == .noModel || document.info.problem == .damagedModel, model.models.current == nil {
                    ModelInstallButton()
                } else {
                    Button(words[.goOn], systemImage: "play.fill") { model.reading.start(document) }.buttonStyle(.borderedProminent)
                }
            }
            .padding(.horizontal, 18)
            .padding(.vertical, 10)
            .background(document.info.state == .failed ? AnyShapeStyle(.gold.opacity(0.14)) : AnyShapeStyle(.tint.opacity(0.08)))
            Divider()
        }
    }

    @ViewBuilder private var icon: some View {
        switch document.info.state {
        case .queued: ProgressView().controlSize(.small)
        case .failed: Image(systemName: "exclamationmark.triangle.fill").foregroundStyle(.gold).accessibilityHidden(true)
        default: Image(systemName: "pause.circle").foregroundStyle(.secondary).accessibilityHidden(true)
        }
    }

    private var line: String {
        let ready = document.readCount, all = document.keys.count
        return switch document.info.state {
        case .queued: isReading && model.reading.activity == .openingModel && ready == 0 ? words[.loading] : words[.readingLine, ready, all]
        case .failed: words[.stateFailed]
        case .paused: words[.pausedLine, ready, all]
        default: words[.toRead, document.waiting.count]
        }
    }

    private var more: String? {
        switch document.info.state {
        case .queued:
            if !isReading { return words[.waitingLine] }
            let time = model.reading.timeLeft(for: document).map { words[.timeLeft, words.duration($0)] }
            return [time, document.readCount > 0 ? words[.canStart] : nil].compactMap(\.self).joined(separator: " · ")
        case .failed:
            return switch document.info.problem {
            case .memory: words[.failedMemory]
            case .noModel: words[.failedNoModel]
            case .unknownModel: words[.modelNeedsApp]
            case .damagedModel: words[.failedDamagedModel]
            default: "\(words[.failedOther]) \(document.info.problemDetails)"
            }
        default:
            return nil
        }
    }
}
