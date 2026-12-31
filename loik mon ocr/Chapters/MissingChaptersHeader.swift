import MonCore
import SwiftUI

struct MissingChaptersHeader: View {
    let count: Int
    @Environment(\.words) private var words

    var body: some View {
        VStack(alignment: .leading, spacing: 3) {
            Text(words[.chaptersMissing, count]).appFont(.subheadline).fontWeight(.semibold)
            Text(words[.chaptersMissingHint]).appFont(.caption).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
        }
        .padding(.vertical, 4)
    }
}
