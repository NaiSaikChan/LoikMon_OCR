import Foundation

/// Why a file cannot be added.
public enum ImportProblem: Error, Equatable, Sendable {
    /// Not a PDF or a picture.
    case type
    case damaged
    case password
    case copy(String)
}
