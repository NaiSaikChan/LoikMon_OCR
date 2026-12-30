import MonCore
import SwiftUI

struct PageRailItem: View {
    let document: BookDocument
    let key: PageKey
    let isOpen: Bool
    let open: () -> Void
    @Environment(\.words) private var words

    private var state: PageState { PageState(document.pages[key]) }

    var body: some View {
        Button(action: open) {
            VStack(spacing: 5) {
                if let what = document.picture(of: key) {
                    PageThumbnail(what: what)
                        .frame(width: 80, height: 104)
                        .opacity(state == .waiting ? 0.55 : 1)
                        .clipShape(.rect(cornerRadius: 5))
                        .overlay { RoundedRectangle(cornerRadius: 5).strokeBorder(isOpen ? AnyShapeStyle(.tint) : AnyShapeStyle(.separator), lineWidth: isOpen ? 2.5 : 1) }
                        .overlay(alignment: .topTrailing) { PageStateMark(state: state).offset(x: 6, y: -6) }
                }
                Text(words.digits(document.number(of: key)))
                    .appFont(.caption)
                    .fontWeight(isOpen ? .semibold : .regular)
                    .foregroundStyle(isOpen ? .primary : .secondary)
            }
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .help(state.explanation(words) ?? words[.page, document.number(of: key)])
        .accessibilityLabel([words[.page, document.number(of: key)], state.explanation(words)].compactMap(\.self).joined(separator: ", "))
        .accessibilityAddTraits(isOpen ? .isSelected : [])
    }
}
