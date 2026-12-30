import Foundation

@testable import MonCore

/// Answers of the Python version, made by `Tests/make_fixtures.py`.
enum Fixture {
    /// The larger set, when LOIKMON_FIXTURES names a folder.
    static let large = ProcessInfo.processInfo.environment["LOIKMON_FIXTURES"].map { URL(filePath: $0) }

    static func load<T: Decodable>(_ name: String, as type: T.Type = T.self) throws -> T {
        let folder = large ?? Bundle.module.resourceURL!.appending(path: "Fixtures")
        return try JSONDecoder().decode(T.self, from: Data(contentsOf: folder.appending(path: "\(name).json")))
    }
}

/// Exactly the same code points. `==` treats different spellings of a character as equal.
func same(_ a: String, _ b: String) -> Bool { a.unicodeScalars.elementsEqual(b.unicodeScalars) }
