import MonCore

extension BookDocument {
    /// The page as it was read: without header and footer, and turned.
    func picture(of key: PageKey) -> PagePicture? {
        guard let file = file(key.file) else { return nil }
        let view = view(of: key)
        return PagePicture(url: url(of: file), kind: file.kind, page: key.page, turn: view.turn, body: view.body)
    }

    /// The whole page of a file, before it is read.
    func picture(of page: Int, in file: SourceFile) -> PagePicture {
        PagePicture(url: url(of: file), kind: file.kind, page: page, turn: file.turns[page] ?? 0)
    }

    /// How a page is called on the screen: its number in the PDF, or its place when there are several files.
    func number(of key: PageKey) -> Int {
        info.files.count == 1 ? key.page : 1 + (keys.firstIndex(of: key) ?? 0)
    }
}
