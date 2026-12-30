import MonCore
import SwiftUI

/// A short note after a change. It goes away by itself.
struct NoticeBar: View {
    let editor: PageEditor
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.words) private var words

    var body: some View {
        ZStack {
            if let notice = editor.notice {
                HStack(spacing: 14) {
                    Text(text(notice)).fixedSize(horizontal: false, vertical: true)
                    if canUndo(notice) { Button(words[.undoIt], action: undo).buttonStyle(.link) }
                }
                .appFont(.callout)
                .padding(.horizontal, 16)
                .padding(.vertical, 10)
                .background(.regularMaterial, in: .rect(cornerRadius: 12))
                .overlay { RoundedRectangle(cornerRadius: 12).strokeBorder(.separator) }
                .shadow(color: .black.opacity(0.12), radius: 8, y: 3)
                .padding(16)
                .transition(reduceMotion ? .opacity : .move(edge: .bottom).combined(with: .opacity))
                .task(id: notice) {
                    AccessibilityNotification.Announcement(text(notice)).post()
                    try? await Task.sleep(for: .seconds(7))
                    if !Task.isCancelled { editor.notice = nil }
                }
            }
        }
        .animation(.smooth(duration: 0.25), value: editor.notice)
    }

    private func undo() {
        editor.undo()
        editor.notice = nil
    }

    private func canUndo(_ notice: PageEditor.Notice) -> Bool {
        switch notice {
        case .removed, .pictureRemoved, .cleared, .replacedBlocks: editor.canUndo
        default: false
        }
    }

    private func text(_ notice: PageEditor.Notice) -> String {
        switch notice {
        case .nothingInBlock: words[.blockEmpty]
        case .doubtfulBlock: words[.blockBad]
        case .replacedBlocks(let count): words[.blockReplaced, count]
        case .removed: words[.removed]
        case .pictureRemoved: words[.pictureRemoved]
        case .cleared: words[.cleared]
        case .blockFailed: words[.blockFailed]
        case .memoryFull: words[.blockMemory]
        case .noModel: words[.failedNoModel]
        }
    }
}
