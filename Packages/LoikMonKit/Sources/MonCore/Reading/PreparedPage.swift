import Foundation

/// A page whose picture is ready to be read.
struct PreparedPage: Sendable {
    let key: PageKey
    let image: RGBImage
    var record: Page.Record
}

/// The answer of the model for one picture, as clean text.
struct PageAnswer: Sendable {
    var text: String
    var warning: Page.Warning?

    init(_ reply: ModelReply) {
        text = ModelAnswer.text(from: reply.text)
        warning = switch reply.ending {
        case .complete: nil
        case .repeats: .repeats
        case .tooLong: .tooLong
        }
    }

    init(text: String, warning: Page.Warning?) { (self.text, self.warning) = (text, warning) }
}
