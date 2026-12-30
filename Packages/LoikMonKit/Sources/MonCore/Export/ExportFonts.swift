import Foundation

/// The fonts that go into exported files, because most computers and readers have no font that stacks Mon letters.
public enum ExportFonts {
    public static let family = "Pyidaungsu"
    /// Has all Mon and Burmese letters.
    public static let main = Bundle.module.url(forResource: "Pyidaungsu-2.5_Regular", withExtension: "ttf")!
    /// For the few characters that the first one lacks.
    public static let spare = Bundle.module.url(forResource: "Padauk-Regular", withExtension: "ttf")!
    public static let spareBold = Bundle.module.url(forResource: "Padauk-Bold", withExtension: "ttf")!
}
