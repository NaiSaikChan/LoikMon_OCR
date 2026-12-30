/// A picture on a page, and how many paragraphs of the text come before it.
public struct PictureMark: Codable, Equatable, Sendable {
    public var box: PageBox
    public var paragraphs: Int

    public init(box: PageBox, paragraphs: Int) { (self.box, self.paragraphs) = (box, paragraphs) }
}
