import Foundation
import MonCore

/// A problem that is shown to the user, in the language of the app.
struct AppAlert: Identifiable {
    let id = UUID()
    let title: Word
    let name: String
    let why: any Error

    init(_ title: Word, _ name: String = "", why: any Error) { (self.title, self.name, self.why) = (title, name, why) }

    func title(_ words: Words) -> String { words[title, name] }

    func message(_ words: Words) -> String {
        switch why as? ImportProblem {
        case .type: words[.fileType]
        case .damaged: words[.fileDamaged]
        case .password: words[.filePassword]
        case .copy(let details): "\(words[.diskProblem])\n\(details)"
        case nil: words[.unknown, why.localizedDescription]
        }
    }
}
