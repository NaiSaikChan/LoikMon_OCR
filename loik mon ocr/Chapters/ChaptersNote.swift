import MonCore
import SwiftUI

/// What the last search did, with the way back.
struct ChaptersNote: View {
    let isLooking: Bool
    let foundNone: Bool
    let count: Int
    /// Nil when there is nothing to go back to.
    let undo: (() -> Void)?
    @Environment(\.words) private var words

    var body: some View {
        HStack(spacing: 8) {
            if isLooking {
                ProgressView().controlSize(.small)
                Text(words[.chaptersFinding]).foregroundStyle(.secondary)
            } else {
                if foundNone { Text(words[.chaptersNone]).foregroundStyle(.secondary) } else if count > 0 { Text(words[.chaptersCount, count]).foregroundStyle(.secondary) }
                if let undo { Button(words[.undoIt], action: undo).buttonStyle(.link) }
            }
        }
        .appFont(.callout)
    }
}
