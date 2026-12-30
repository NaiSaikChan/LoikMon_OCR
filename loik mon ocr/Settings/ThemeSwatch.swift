import SwiftUI

struct ThemeSwatch: View {
    let color: Color
    let label: String
    let isChosen: Bool
    let choose: () -> Void

    var body: some View {
        Button(action: choose) {
            Circle()
                .fill(color)
                .frame(width: 20, height: 20)
                .overlay { if isChosen { Image(systemName: "checkmark").font(.caption.bold()).foregroundStyle(.white) } }
                .padding(3)
                .overlay { if isChosen { Circle().strokeBorder(color, lineWidth: 1.5) } }
                .contentShape(.circle)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(label)
        .accessibilityAddTraits(isChosen ? .isSelected : [])
    }
}
