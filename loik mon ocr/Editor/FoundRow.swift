import MonCore
import SwiftUI

struct FoundRow: View {
    let item: Library.Found
    let number: Int
    @Environment(\.words) private var words

    var body: some View {
        VStack(alignment: .leading, spacing: 3) {
            HStack {
                Text(words[.page, number]).fontWeight(.medium)
                Spacer()
                if item.count > 1 { Text(words.digits(item.count)).foregroundStyle(.secondary) }
            }
            .appFont(.caption)
            Text("\(item.before)\(Text(item.match).bold().foregroundStyle(.tint))\(item.after)")
                .font(AppFont.font(.body, .mon))
                .lineLimit(2)
        }
        .padding(.vertical, 4)
        .contentShape(.rect)
    }
}
