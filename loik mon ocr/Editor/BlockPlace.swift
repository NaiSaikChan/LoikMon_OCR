import MonCore

/// A box on the picture and the paragraphs in it. Without paragraphs it was seen, but not read.
struct BlockPlace: Identifiable {
    let id: PageBox
    let label: String
    let number: Int
    var blocks: [EditorBlock.ID]
    let isBeingRead: Bool
    let isPicture: Bool
}
