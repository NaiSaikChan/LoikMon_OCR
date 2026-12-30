import Foundation

/// Why a model could not be installed.
public enum ModelProblem: Error, Equatable, Sendable {
    case offline
    case server(Int)
    /// The published model lacks a file.
    case notComplete
    /// A downloaded file is not what was published.
    case damaged
    /// Bytes that are missing on the disk.
    case diskFull(Int)
    /// The model is made for a newer version of this app.
    case needsNewApp
    case other(String)

    init(_ error: any Error) {
        switch error {
        case let problem as ModelProblem: self = problem
        case ReaderError.unknownModel: self = .needsNewApp
        case ReaderError.damagedModel: self = .damaged
        default:
            let error = error as NSError
            self = switch (error.domain, error.code) {
            case (NSURLErrorDomain, _): .offline
            case (NSCocoaErrorDomain, CocoaError.fileWriteOutOfSpace.rawValue): .diskFull(0)
            default: .other(error.localizedDescription)
            }
        }
    }
}
