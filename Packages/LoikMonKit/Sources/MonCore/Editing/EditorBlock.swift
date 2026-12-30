import Foundation

/// A paragraph while it is being edited.
public struct EditorBlock: Identifiable, Equatable, Sendable {
    public let id: UUID
    public var content: TextBlock
    /// The user drew it, and the model is still reading it.
    public var isBeingRead: Bool

    public init(_ content: TextBlock = TextBlock(), id: UUID = UUID(), isBeingRead: Bool = false) {
        (self.id, self.content, self.isBeingRead) = (id, content, isBeingRead)
    }

    public var plainText: String { StyledPiece.plain(content.text) }
    var isEmpty: Bool { content.text.trimmed.isEmpty && content.place.boxes.isEmpty && !isBeingRead }
}
