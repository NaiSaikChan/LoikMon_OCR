import Foundation

/// Plain text.
public enum TextExport {
    public static func data(_ book: ExportBook) -> Data {
        let pages = book.pages.compactMap { page -> String? in
            let texts = page.parts.compactMap { part in if case .text(let block) = part { StyledPiece.plain(block.text) } else { nil } }
            guard !texts.isEmpty else { return nil }
            let text = texts.joined(separator: "\n\n")
            return book.startsPages ? "[\(page.name)]\n\n\(text)" : text
        }
        return Data((pages.joined(separator: book.startsPages ? "\n\n\n" : "\n\n") + "\n").utf8)
    }
}
