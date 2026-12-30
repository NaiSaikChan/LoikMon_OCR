import Foundation

/// In a text, a table is a paragraph in which every line is one row: `| cell | cell |`. The model writes HTML.
public enum TextTable {
    private static let table = Pattern("<table[^>]*>(.*?)(?:</table>|$)", options: .dotMatchesLineSeparators)
    private static let row = Pattern("<tr[^>]*>")
    private static let cell = Pattern("<t[dh][^>]*>")
    private static let tag = Pattern("<[^>]+>")

    /// The cells of a paragraph that is a table, row by row, or nil. All rows get the same number of cells.
    public static func rows(of paragraph: String) -> [[String]]? {
        let lines = paragraph.components(separatedBy: "\n").map(\.trimmed).filter { !$0.isEmpty }
        guard !lines.isEmpty, lines.allSatisfy({ $0.utf16.count > 2 && $0.utf16.first == 0x7C && $0.utf16.last == 0x7C })
        else { return nil }
        let rows = lines.map { $0.part(1, $0.utf16Length - 1).components(separatedBy: "|").map(\.trimmed) }
        let width = rows.map(\.count).max() ?? 0
        return rows.map { $0 + Array(repeating: "", count: width - $0.count) }
    }

    public static func text(of rows: [[String]]) -> String {
        rows.map { "| " + $0.map(oneLine).joined(separator: " | ") + " |" }.joined(separator: "\n")
    }

    private static func oneLine(_ cell: String) -> String {
        cell.replacingExactly("|", with: "/").unicodeScalars.split(whereSeparator: \.isSpace).map { String($0) }.joined(separator: " ")
    }

    /// The tables in the model's answer as paragraphs of `| cell | cell |` lines. The rest stays HTML.
    static func fromHTML(_ answer: String) -> String {
        table.replacing(in: answer) { match in
            let rows = row.split(match.groups[1] ?? "").map { row in
                cell.split(row).dropFirst().map { tag.replacing(in: $0) { _ in " " } }
            }.filter { $0.contains { !$0.trimmed.isEmpty } }
            return rows.isEmpty ? "" : "</p>\(text(of: rows))</p>"
        }
    }
}
