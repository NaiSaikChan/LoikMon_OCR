import Foundation

/// Which picture of a page is needed.
public struct PagePicture: Hashable, Sendable {
    public let url: URL
    public let kind: SourceFile.Kind
    public let page: Int
    /// Degrees clockwise.
    public let turn: Int
    /// The part of the page before it is turned.
    public let body: PageBody
    /// Only this part of the turned page, in thousandths.
    public let box: PageBox?

    public init(url: URL, kind: SourceFile.Kind, page: Int, turn: Int = 0, body: PageBody = .whole, box: PageBox? = nil) {
        (self.url, self.kind, self.page, self.turn, self.body, self.box) = (url, kind, page, turn, body, box)
    }
}

/// Something that draws pages: PDFKit and ImageIO in the app, a stand-in in tests.
public protocol PageSource: Sendable {
    /// Looks into a file. Its content decides what it is, not its name. Throws `ImportProblem`.
    func inspect(_ url: URL) async throws -> (kind: SourceFile.Kind, pageCount: Int)
    /// The picture at the size at which the model reads: `ReadingSize.pixels` for the whole page.
    func picture(_ what: PagePicture) async throws -> RGBImage
    /// Gray pictures of whole pages of a PDF, `ReadingSize.small` pixels high.
    func smallPictures(of url: URL, pages: [Int]) async throws -> [Int: GrayImage]
    /// How many characters the PDF itself holds in this part of the page.
    func lettersInside(_ url: URL, page: Int, body: PageBody) async -> Int
}

/// The sizes of pictures that the model was trained with.
public enum ReadingSize {
    public static let pixels = 2_000_000.0
    public static let mostEnlarged = 2.6
    public static let small = Margins.height

    /// How much a picture with this many pixels is enlarged (above 1) or made smaller.
    public static func scale(pixels: Double) -> Double { min(mostEnlarged, (Self.pixels / pixels).squareRoot()) }
}
