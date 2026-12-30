import Foundation

/// Prepares a page for a second reading, after the model repeated itself or left something out.
enum PageCleaner {
    /// Paper and the print that shines through from its other side become white. It is paler than the print in front.
    static func withoutShowThrough(_ image: RGBImage) -> RGBImage {
        var gray = image.gray
        let paper = gray.percentile(0.5), black = gray.percentile(0.01)
        guard paper - black >= 40 else { return image }  // an almost empty page
        let levels = (0...255).map { UInt8(min(1, max(0, (Double($0) - black) / ((paper - black) * 0.55))) * 255) }
        for i in gray.pixels.indices { gray.pixels[i] = levels[Int(gray.pixels[i])] }
        return RGBImage(gray)
    }

    /// The page in two parts: its two columns if it has them, else top and bottom, cut where nothing is printed.
    static func halves(_ image: RGBImage) -> [RGBImage] {
        let ink = InkMap(image.gray), rows = ink.rowCounts()
        guard let first = rows.firstIndex(where: { $0 > 0 }), let last = rows.lastIndex(where: { $0 > 0 }) else { return [image] }
        let width = Double(image.width), high = Double(last + 1 - first)

        let left = Int(width * 0.4), right = Int(width * 0.6)
        let columns = ink.columnCounts(rows: first..<last + 1)[left..<right].map { Double($0) / high < 0.003 }
        if let gap = widest(InkMap.runs(columns, gap: 0)), Double(gap.count) >= width * 0.015 {
            let cut = left + (gap.lowerBound + gap.upperBound) / 2
            return [
                image.cropped(x0: 0, y0: 0, x1: cut, y1: image.height),
                image.cropped(x0: cut, y0: 0, x1: image.width, y1: image.height),
            ]
        }
        let start = first + Int(high * 0.35), end = first + Int(high * 0.65)
        guard start < end, let gap = widest(InkMap.runs(rows[start..<end].map { $0 == 0 }, gap: 0)) else { return [image] }
        let cut = start + (gap.lowerBound + gap.upperBound) / 2
        return [
            image.cropped(x0: 0, y0: 0, x1: image.width, y1: cut),
            image.cropped(x0: 0, y0: cut, x1: image.width, y1: image.height),
        ]
    }

    private static func widest(_ gaps: [Range<Int>]) -> Range<Int>? {
        gaps.max { ($0.count, $0.lowerBound + $0.upperBound) < ($1.count, $1.lowerBound + $1.upperBound) }
    }
}
