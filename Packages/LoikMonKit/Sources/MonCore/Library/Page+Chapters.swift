import Foundation

extension Page {
    /// The number of each block with a chapter, and its mark. Quick for the many pages that have none.
    var chapterMarks: [(block: Int, content: TextBlock)] {
        guard places?.contains(where: { $0.chapter != nil }) == true else { return [] }
        return blocks.enumerated().filter { $1.place.chapter != nil }.map { (block: $0, content: $1) }
    }

    /// Changes only the places, never the text.
    mutating func setPlaces(_ change: (_ block: Int, _ place: inout Placement) -> Void) {
        var blocks = blocks
        for i in blocks.indices where !blocks[i].isPicture { change(i, &blocks[i].place) }
        places = blocks.filter { !$0.isPicture }.map(\.place)
    }

    mutating func setChapter(_ mark: ChapterMark?, block: Int) {
        setPlaces { i, place in
            guard i == block else { return }
            place.chapter = mark
            if mark?.isAbove == false, !TextBlock.headings.contains(place.label) { place.label = "Section-Header" }
        }
    }

    mutating func removeChapters() {
        if !chapterMarks.isEmpty { setPlaces { $1.chapter = nil } }
    }

    /// The page was read again, or is back to what was read: its chapters begin at the same titles.
    mutating func takeChapters(from old: Page) {
        for (_, content) in old.chapterMarks {
            guard var mark = content.place.chapter else { continue }
            let key = TitleKey(content.text), blocks = blocks
            let found = blocks.indices.filter { !blocks[$0].isPicture && blocks[$0].place.chapter == nil }
                .map { (block: $0, likeness: key.likeness(to: TitleKey(blocks[$0].text), least: 0.6)) }.max { $0.likeness < $1.likeness }
            guard let found else { continue }
            if found.likeness == 0 { mark = ChapterMark(title: content.chapterTitle ?? "", level: mark.level, isAbove: true) }
            setChapter(mark, block: found.block)
        }
    }
}
