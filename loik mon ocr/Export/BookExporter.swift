import Foundation
import MonCore

/// Puts the pages of a document into a file.
struct BookExporter {
    enum Problem: Error { case noText }

    let document: BookDocument
    let images: PageImages
    let font: ExportFont

    func write(_ keys: [PageKey], as format: ExportFormat, startsPages: Bool, to url: URL) async throws {
        let pages = keys.compactMap { key -> ExportBook.Page? in
            guard let page = document.pages[key], page.again == nil else { return nil }
            return ExportBook.Page(name: String(document.number(of: key)), blocks: page.blocks.filter { !$0.text.trimmed.isEmpty })
        }
        let details = document.info.book
        var book = ExportBook(title: document.title, pages: pages)
        guard !book.pages.isEmpty else { throw Problem.noText }
        (book.author, book.language, book.year, book.startsPages) = (details.author, details.language, details.year, startsPages)
        book.font = font
        if format != .text { book.cover = try? await cover(details.cover) }
        try await Self.write(book, as: format, to: url)
    }

    private func cover(_ kind: BookDetails.Cover) async throws -> (jpeg: Data, width: Int, height: Int)? {
        switch kind {
        case .none: nil
        case .ownPicture: try await images.cover(PagePicture(url: document.ownCover, kind: .image, page: 1))
        case .firstPage:
            if let file = document.info.files.first { try await images.cover(document.picture(of: 1, in: file)) } else { nil }
        }
    }

    @concurrent private nonisolated static func write(_ book: ExportBook, as format: ExportFormat, to url: URL) async throws {
        let data = switch format {
        case .word: try WordExport.data(book)
        case .epub: try EPUBExport.data(book)
        case .text: TextExport.data(book)
        case .pdf: try PDFExport.data(book)
        }
        try data.write(to: url, options: .atomic)
    }
}
