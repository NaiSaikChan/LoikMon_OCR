import MonCore
import SwiftUI

/// Lies over the page while the user marks a part of it with the mouse.
struct MarkingArea: NSViewRepresentable {
    /// The box so far, and nil at the end.
    let onChange: (PageBox?) -> Void
    let onMarked: (PageBox) -> Void
    let onCancel: () -> Void

    func makeNSView(context: Context) -> MarkingView { MarkingView() }

    func updateNSView(_ view: MarkingView, context: Context) {
        (view.onChange, view.onMarked, view.onCancel) = (onChange, onMarked, onCancel)
    }

    func sizeThatFits(_ proposal: ProposedViewSize, nsView: MarkingView, context: Context) -> CGSize? { proposal.replacingUnspecifiedDimensions() }
}
