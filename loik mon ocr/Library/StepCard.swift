import MonCore
import SwiftUI

struct StepCard: View {
    let number: Int
    let image: String
    let title: Word
    let text: Word
    @Environment(\.words) private var words

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Label("\(words.digits(number)). \(words[title])", systemImage: image).appFont(.headline).fontWeight(.semibold)
            Text(words[text]).appFont(.callout).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity, alignment: .topLeading)
        .padding(14)
        .background(.background, in: .rect(cornerRadius: 12))
        .accessibilityElement(children: .combine)
    }
}
