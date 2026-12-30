import Foundation

/// Moves the box that the model gives for a picture to its real edges. The model is off by up to about 1% of the page,
/// so that a thin strip can be missing, or there is an uneven white border.
struct PictureEdges: Sendable {
    private static let reach = 0.012  // how far an edge moves, as a share of the page
    private static let enough = 0.004  // share of a row that is printed when the picture goes on there

    private let gray: GrayImage
    private let paper: Double
    private let least: Double  // difference from the paper that counts as printed
    private let isPhoto: Bool

    init(_ gray: GrayImage) {
        self.gray = gray
        paper = gray.percentile(0.5)
        let noise = gray.percentile(0.9) - paper
        (least, isPhoto) = (max(28, 2.5 * noise), noise > 40)
    }

    /// The picture fills most of the page, so that there is no paper to compare with.
    static func isPhoto(_ gray: GrayImage) -> Bool { PictureEdges(gray).isPhoto }

    func fitted(_ box: PageBox) -> PageBox {
        guard !isPhoto, box.isValid else { return box }
        let (w, h) = (Double(gray.width) / 1000, Double(gray.height) / 1000)
        let x0 = Int(Double(box.x0) * w), x1 = max(x0 + 1, Int(Double(box.x1) * w)), y0 = Int(Double(box.y0) * h), y1 = max(y0 + 1, Int(Double(box.y1) * h))
        let columns = x0..<min(gray.width, x1), rows = y0..<min(gray.height, y1)
        guard !columns.isEmpty, !rows.isEmpty else { return box }
        let high = Int(Double(gray.height) * Self.reach), wide = Int(Double(gray.width) * Self.reach)
        let top = edge(rows.lowerBound, step: -1, most: high, size: gray.height) { row($0, columns) }
        let bottom = edge(rows.upperBound - 1, step: 1, most: high, size: gray.height) { row($0, columns) }
        let left = edge(columns.lowerBound, step: -1, most: wide, size: gray.width) { column($0, rows) }
        let right = edge(columns.upperBound - 1, step: 1, most: wide, size: gray.width) { column($0, rows) }
        let new = PageBox(
            max(0, Int((Double(left) / w).rounded(.down))), max(0, Int((Double(top) / h).rounded(.down))),
            min(1000, Int((Double(right + 1) / w).rounded(.up))), min(1000, Int((Double(bottom + 1) / h).rounded(.up))))
        return new.isValid ? new : box
    }

    /// Outward until the first empty line, or inward to the first printed one. Stays where it is when neither is near.
    private func edge(_ start: Int, step: Int, most: Int, size: Int, isPrinted: (Int) -> Bool) -> Int {
        let wasPrinted = isPrinted(start), step = wasPrinted ? step : -step
        var at = start
        for _ in 0..<most {
            let next = at + step
            guard (0..<size).contains(next) else { return wasPrinted ? at : start }
            if isPrinted(next) != wasPrinted { return wasPrinted ? at : next }
            at = next
        }
        return start
    }

    private func isPrinted(_ i: Int) -> Bool { abs(Double(gray.pixels[i]) - paper) > least }

    private func row(_ y: Int, _ columns: Range<Int>) -> Bool {
        var count = 0
        for x in columns where isPrinted(y * gray.width + x) { count += 1 }
        return Double(count) > max(1, Double(columns.count) * Self.enough)
    }

    private func column(_ x: Int, _ rows: Range<Int>) -> Bool {
        var count = 0
        for y in rows where isPrinted(y * gray.width + x) { count += 1 }
        return Double(count) > max(1, Double(rows.count) * Self.enough)
    }
}
