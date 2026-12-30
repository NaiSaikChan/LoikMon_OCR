import SwiftUI

/// A few choices side by side. The one of macOS cannot show its texts in another font than the system's.
struct ChoiceBar<Value: Hashable>: View {
    struct Choice: Identifiable {
        let id: Value
        let title: String
        var image: String?
    }

    /// What is chosen here, for VoiceOver.
    let label: String
    let choices: [Choice]
    @Binding var selection: Value
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Namespace private var space

    var body: some View {
        HStack(spacing: 2) {
            ForEach(choices) { choice in
                let isChosen = choice.id == selection
                Button { selection = choice.id } label: {
                    HStack(spacing: 6) {
                        if let image = choice.image { Image(systemName: image).accessibilityHidden(true) }
                        Text(choice.title).lineLimit(1).fixedSize()
                    }
                    .foregroundStyle(isChosen ? AnyShapeStyle(.white) : AnyShapeStyle(.primary))
                    .padding(.horizontal, 13)
                    .padding(.vertical, 4)
                    .frame(minHeight: 28)
                    .background {
                        if isChosen { Capsule().fill(.tint).matchedGeometryEffect(id: "chosen", in: space) }
                    }
                    .contentShape(.capsule)
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(isChosen ? .isSelected : [])
            }
        }
        .padding(2)
        .background(.quaternary, in: .capsule)
        .animation(reduceMotion ? nil : .smooth(duration: 0.2), value: selection)
        .accessibilityElement(children: .contain)
        .accessibilityLabel(label)
    }
}
