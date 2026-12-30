import SwiftUI

struct HintBubble: View {
    let text: String

    var body: some View {
        Text(text)
            .appFont(.caption)
            .multilineTextAlignment(.leading)
            .frame(maxWidth: 300, alignment: .leading)
            .fixedSize()
            .padding(.horizontal, 9)
            .padding(.vertical, 5)
            .background(.background, in: .rect(cornerRadius: 6))
            .overlay { RoundedRectangle(cornerRadius: 6).strokeBorder(.separator) }
    }
}
