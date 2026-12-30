import SwiftUI

struct PageStateMark: View {
    let state: PageState

    var body: some View {
        switch state {
        case .read: EmptyView()
        case .waiting: mark("clock.fill", .gray)
        case .failed: mark("exclamationmark.triangle.fill", .red)
        case .look: mark("eye.fill", .gold)
        case .checked: mark("checkmark.circle.fill", .leaf)
        }
    }

    private func mark(_ image: String, _ color: Color) -> some View {
        Image(systemName: image)
            .font(.system(size: 11, weight: .bold))
            .foregroundStyle(.white)
            .padding(4)
            .background(color, in: .circle)
            .overlay { Circle().strokeBorder(.background, lineWidth: 1.5) }
            .accessibilityHidden(true)
    }
}
