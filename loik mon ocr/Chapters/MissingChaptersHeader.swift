import MonCore
import SwiftUI

struct MissingChaptersHeader: View {
    let count: Int
    @Environment(\.words) private var words

    var body: some View {
        VStack(alignment: .leading, spacing: 3) {
            Text(words[.chaptersMissing, count]).appFont(.subheadline).fontWeight(.semibold)
            Text(words[.chaptersMissingHint]).appFont(.caption).foregroundStyle(.secondary)
        }
        .padding(.vertical, 4)
    }
}
