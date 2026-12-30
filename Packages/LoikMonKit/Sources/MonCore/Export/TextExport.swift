import Foundation

/// Plain text.
public enum TextExport {
    public static func data(_ book: ExportBook) -> Data {
        let pages = book.pages.map { page in
            let text = page.blocks.map { StyledPiece.plain($0.text) }.joined(separator: "\n\n")
            return book.startsPages ? "[\(page.name)]\n\n\(text)" : text
        }
        return Data((pages.joined(separator: book.startsPages ? "\n\n\n" : "\n\n") + "\n").utf8)
    }
}
