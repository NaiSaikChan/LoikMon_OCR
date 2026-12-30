import Foundation

/// The fonts that come with the app. All three stack Mon letters correctly, and their licence (OFL) allows them in files.
public enum BundledFont: String, CaseIterable, Identifiable, Sendable {
    case pyidaungsu, anonta, padauk
    public var id: Self { self }

    /// The name that programs know it by.
    public var family: String {
        switch self {
        case .pyidaungsu: "Pyidaungsu"
        case .anonta: "MON3 Anonta 1"
        case .padauk: "Padauk"
        }
    }

    /// The name on the screen.
    public var title: String { self == .anonta ? "mm3anonta (MON3 Anonta 1)" : family }

    public var regular: URL {
        switch self {
        case .pyidaungsu: Self.file("Pyidaungsu-2.5_Regular")
        case .anonta: Self.file("mm3anonta")
        case .padauk: Self.file("Padauk-Regular")
        }
    }

    /// Only Padauk has letters of its own for bold.
    public var bold: URL? { self == .padauk ? Self.file("Padauk-Bold") : nil }

    public static var files: [URL] { allCases.flatMap { [$0.regular, $0.bold].compactMap(\.self) } }

    private static func file(_ name: String) -> URL { Bundle.module.url(forResource: name, withExtension: "ttf")! }
}
