/// A key that can do something with the whole paragraph. Places are in UTF-16 units.
enum ParagraphKey {
    case newLine(at: Int), backspaceAtStart, up, down, tab(isBack: Bool)
}
