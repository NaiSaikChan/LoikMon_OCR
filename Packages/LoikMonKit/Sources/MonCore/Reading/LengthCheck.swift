import Foundation

/// Compares how much was read with how much text the PDF itself holds. That text is only counted, never copied: old Mon
/// fonts store other letters than they show. But the count shows when the model skipped or repeated something.
enum LengthCheck {
    /// The share of the characters that may differ from what the other pages lead to expect.
    static let allowed = 0.04
    private static let enoughPages = 8, enoughLetters = 200

    /// Characters read for each one that the PDF holds, or nil when its text is of no use.
    static func usual(_ pages: some Sequence<Page>) -> Double? {
        let ratios = pages.compactMap { page in
            page.status == .read && page.record.inside >= enoughLetters && page.warning == nil
                ? Double(page.record.read) / Double(page.record.inside) : nil
        }
        guard ratios.count >= enoughPages else { return nil }
        let middle = median(ratios)
        guard middle > 0 else { return nil }
        // A hidden text of poor quality varies from page to page.
        return median(ratios.map { abs($0 / middle - 1) }) <= allowed / 2 ? middle : nil
    }

    /// How far the number of characters is from what is expected, or 0 when that is not known.
    static func distance(_ record: Page.Record, usual: Double?) -> Double {
        guard let usual, record.inside >= enoughLetters else { return 0 }
        return abs(Double(record.read) / (Double(record.inside) * usual) - 1)
    }

    static func median(_ values: [Double]) -> Double {
        let sorted = values.sorted(), half = sorted.count / 2
        return sorted.isEmpty ? 0 : sorted.count % 2 == 1 ? sorted[half] : (sorted[half - 1] + sorted[half]) / 2
    }
}
