import MonCore
import SwiftUI

struct HintModifier: ViewModifier {
    let text: String
    @Environment(\.words) private var words
    @State private var id = UUID()
    @State private var waiting: Task<Void, Never>?

    func body(content: Content) -> some View {
        content
            .onHover { isInside in
                waiting?.cancel()
                guard isInside else { return HintWindow.shared.hide(id) }
                let start = Date.now
                waiting = Task {
                    try? await Task.sleep(for: .milliseconds(700))
                    if !Task.isCancelled { HintWindow.shared.show(text, words.language, for: id, since: start) }
                }
            }
            .onDisappear(perform: hide)
            .accessibilityHint(text)
    }

    private func hide() {
        waiting?.cancel()
        HintWindow.shared.hide(id)
    }
}

extension View {
    /// Explains a button when the pointer rests on it.
    func hint(_ text: String) -> some View { modifier(HintModifier(text: text)) }
}
