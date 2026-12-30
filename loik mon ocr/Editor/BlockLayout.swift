import MonCore
import SwiftUI

/// Places views at their boxes, which are in thousandths of the page.
struct BlockLayout: Layout {
    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize { proposal.replacingUnspecifiedDimensions() }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        for view in subviews {
            guard let box = view[PageBoxKey.self] else { continue }
            let x = bounds.width / 1000, y = bounds.height / 1000
            view.place(
                at: CGPoint(x: bounds.minX + Double(box.x0) * x, y: bounds.minY + Double(box.y0) * y),
                proposal: ProposedViewSize(width: Double(box.width) * x, height: Double(box.height) * y))
        }
    }
}
