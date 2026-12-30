import Foundation

/// The font of an exported book: one of the app, or one that is installed on the Mac.
public struct ExportFont: Equatable, Sendable {
    /// A font that goes into the file. Most computers and readers have none that stacks Mon letters.
    public struct Embedded: Equatable, Sendable {
        public let family: String
        public let file: URL
    }

    public let family: String
    /// The font itself. Nil when it may not or cannot be put into a file.
    public let file: URL?
    /// Whether it has the Mon letters. If not, they are written in Pyidaungsu.
    public let hasMon: Bool

    public init(family: String, file: URL?, hasMon: Bool) { (self.family, self.file, self.hasMon) = (family, file, hasMon) }
    public init(_ font: BundledFont) { self.init(family: font.family, file: font.regular, hasMon: true) }

    private static let spare = Embedded(family: BundledFont.pyidaungsu.family, file: BundledFont.pyidaungsu.regular)
    private var own: [Embedded] { file.map { [Embedded(family: family, file: $0)] } ?? [] }

    /// The font for the Mon letters in a program that asks for one font for each script, such as Word.
    var monFamily: String { hasMon ? family : Self.spare.family }
    /// For Word, which takes what the reader's computer has when a font is missing.
    var embeddedForScripts: [Embedded] { own + (hasMon ? [] : [Self.spare]) }
    /// For EPUB, whose readers go through a list of fonts letter by letter.
    var embeddedAsList: [Embedded] { own + (hasMon && file != nil ? [] : [Self.spare]) }
}
