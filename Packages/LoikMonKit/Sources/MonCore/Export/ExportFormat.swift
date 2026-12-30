import Foundation

public enum ExportFormat: String, CaseIterable, Identifiable, Sendable {
    case word = "docx", epub, pdf, text = "txt"
    public var id: Self { self }

    /// A file name that macOS, Windows and Linux accept.
    public func fileName(for name: String) -> String {
        let forbidden = Set("\\/:*?\"<>|".unicodeScalars)
        let allowed = String(scalars: name.unicodeScalars.map { forbidden.contains($0) || $0.value < 32 ? " " : $0 })
        let ends = CharacterSet(charactersIn: " .")
        var name = allowed.split(separator: " ").joined(separator: " ").trimmingCharacters(in: ends)
        if name.lowercased().hasSuffix(".\(rawValue)") { name = String(name.dropLast(rawValue.count + 1)).trimmingCharacters(in: ends) }
        if name.isEmpty { name = "LoikMon OCR" }
        while name.utf8.count > 240 - rawValue.count { name.removeLast() }  // file systems count bytes
        return "\(name).\(rawValue)"
    }
}
