import Foundation

/// What the model wrote about one picture.
public struct ModelReply: Sendable, Equatable {
    public enum Ending: Sendable, Equatable {
        case complete
        /// The model wrote the same words again and again, and was stopped.
        case repeats
        /// The answer reached the longest length that is allowed.
        case tooLong
    }

    public var text: String
    public var tokens: Int
    public var ending: Ending

    public init(text: String, tokens: Int, ending: Ending = .complete) {
        (self.text, self.tokens, self.ending) = (text, tokens, ending)
    }
}

/// The two questions that the model was trained on. Do not change a word of them.
public enum ModelQuestion: Sendable {
    case text, layout

    public var prompt: String {
        switch self {
        case .text: "OCR this block image to HTML."
        case .layout:
            "Output the layout of this image as JSON. Each entry is a dict with \"label\", \"bbox\", and \"count\" fields. Bbox is x0 y0 x1 y1, normalized 0-1000."
        }
    }

    /// The longest answer, in tokens.
    public var limit: Int { self == .text ? 4600 : 2500 }
}

public enum ReaderError: Error, Equatable {
    /// There is not enough memory for so many pictures at once.
    case outOfMemory
    /// No model is installed.
    case noModel
    /// The model needs a newer version of this app.
    case unknownModel(String)
    /// A file of the model is missing or damaged.
    case damagedModel(String)
}

/// Something that reads pictures: the model in the app, a stand-in in tests.
public protocol PageReader: Sendable {
    /// Opens the model, if it is not open yet. The other calls do it too.
    func open() async throws
    func read(_ images: [RGBImage], _ question: ModelQuestion) async throws -> [ModelReply]
    /// Gives the memory of the model back. The next call opens it again.
    func close() async
}
