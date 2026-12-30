import MonCore
import SwiftUI

struct DropHint: View {
    @Environment(\.words) private var words

    var body: some View {
        VStack(spacing: 12) {
            Image(systemName: "arrow.down.doc.fill").font(.system(size: 44)).foregroundStyle(.tint)
            Text(words[.dropNow]).appFont(.title2).bold()
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(.ultraThinMaterial)
        .overlay { RoundedRectangle(cornerRadius: 14).strokeBorder(.tint, style: StrokeStyle(lineWidth: 3, dash: [10, 7])).padding(10) }
        .allowsHitTesting(false)
    }
}
