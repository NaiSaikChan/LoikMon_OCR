import AppKit
import MonCore

/// The text of one paragraph or cell. Bold and italic are the only styles, and they come from the marks in the text.
///
/// Most Mon fonts have no bold or italic letters. They are drawn then: bold with a thin line around the letters, italic slanted.
final class ParagraphTextView: NSTextView, NSLayoutManagerDelegate {
    /// The styles that a letter has.
    static let boldKey = NSAttributedString.Key("com.loikmon.bold"), italicKey = NSAttributedString.Key("com.loikmon.italic")

    var fontFamily = BundledFont.pyidaungsu.family {
        didSet { if fontFamily != oldValue { faces = [:] } }
    }
    var fontSize = 18.0 {
        didSet { if fontSize != oldValue { faces = [:] } }
    }
    var isHeading = false {
        didSet { if isHeading != oldValue { faces = [:] } }
    }
    /// The faces that were used: 1 is bold, 2 italic.
    private var faces: [Int: MonFont.Face] = [:]
    /// The text with its marks, as it was last shown or typed.
    private(set) var markup = ""
    var onFocus: (() -> Void)?

    static func make() -> ParagraphTextView {
        let storage = NSTextStorage(), layout = NSLayoutManager(), container = NSTextContainer(size: CGSize(width: 100, height: CGFloat.greatestFiniteMagnitude))
        container.widthTracksTextView = true
        container.lineFragmentPadding = 0
        layout.addTextContainer(container)
        storage.addLayoutManager(layout)
        let view = ParagraphTextView(frame: .zero, textContainer: container)
        layout.delegate = view
        view.drawsBackground = false
        view.isRichText = true
        view.importsGraphics = false
        view.allowsUndo = false  // the page has its own undo, for text and blocks together
        view.usesFontPanel = false
        view.usesFindBar = false
        view.isAutomaticQuoteSubstitutionEnabled = false
        view.isAutomaticDashSubstitutionEnabled = false
        view.isAutomaticTextReplacementEnabled = false
        view.isAutomaticSpellingCorrectionEnabled = false
        view.isContinuousSpellCheckingEnabled = false
        view.isVerticallyResizable = false  // SwiftUI sets the height; both together draw the text in the wrong place
        view.isHorizontallyResizable = false
        view.textContainerInset = CGSize(width: 0, height: 3)
        return view
    }

    // MARK: Text and marks

    private var paragraphStyle: NSParagraphStyle {
        let style = NSMutableParagraphStyle()
        style.minimumLineHeight = (fontSize * (isHeading ? 1.25 : 1) * 1.75).rounded()
        style.lineBreakMode = .byWordWrapping
        return style
    }

    private func attributes(bold: Bool, italic: Bool) -> [NSAttributedString.Key: Any] {
        let isBold = bold || isHeading, number = (isBold ? 1 : 0) + (italic ? 2 : 0)
        let face = faces[number] ?? MonFont(family: fontFamily).face(size: isHeading ? fontSize * 1.25 : fontSize, bold: isBold, italic: italic)
        faces[number] = face
        var out: [NSAttributedString.Key: Any] = [.font: face.font as NSFont, .foregroundColor: NSColor.textColor, .paragraphStyle: paragraphStyle]
        if face.isStroked { out[.strokeWidth] = -3 }
        if face.isSlanted { out[.obliqueness] = 0.2 }
        if bold { out[Self.boldKey] = true }
        if italic { out[Self.italicKey] = true }
        return out
    }

    func show(_ text: String) {
        let whole = NSMutableAttributedString()
        for piece in StyledPiece.pieces(of: text) {
            whole.append(NSAttributedString(string: piece.text, attributes: attributes(bold: piece.bold, italic: piece.italic)))
        }
        let old = selectedRange()
        textStorage?.setAttributedString(whole)
        markup = text
        let length = whole.length
        setSelectedRange(NSRange(location: min(old.location, length), length: min(old.length, max(0, length - old.location))))
        if length == 0 { typingAttributes = attributes(bold: false, italic: false) }
    }

    /// Reads the marks back from the letters after a change.
    func readMarkup() -> String {
        guard let textStorage else { return "" }
        var pieces: [StyledPiece] = []
        textStorage.enumerateAttributes(in: NSRange(location: 0, length: textStorage.length)) { styles, range, _ in
            pieces.append(StyledPiece(bold: styles[Self.boldKey] != nil, italic: styles[Self.italicKey] != nil, text: (textStorage.string as NSString).substring(with: range)))
        }
        markup = StyledPiece.markup(pieces)
        return markup
    }

    // MARK: Bold and italic

    /// Asks the text that has the cursor.
    static func send(_ action: Selector) { NSApp.sendAction(action, to: nil, from: nil) }

    @objc func toggleBold(_ sender: Any?) { toggle(Self.boldKey) }
    @objc func toggleItalic(_ sender: Any?) { toggle(Self.italicKey) }

    private func toggle(_ key: NSAttributedString.Key) {
        let range = selectedRange()
        guard isEditable, let textStorage else { return }
        if range.length == 0 {  // for what is typed next
            let isOn = typingAttributes[key] != nil
            let bold = key == Self.boldKey ? !isOn : typingAttributes[Self.boldKey] != nil
            let italic = key == Self.italicKey ? !isOn : typingAttributes[Self.italicKey] != nil
            typingAttributes = attributes(bold: bold, italic: italic)
            return
        }
        guard shouldChangeText(in: range, replacementString: nil) else { return }
        var isEverywhere = true
        textStorage.enumerateAttribute(key, in: range) { value, _, _ in if value == nil { isEverywhere = false } }
        textStorage.beginEditing()
        textStorage.enumerateAttributes(in: range) { styles, part, _ in
            let bold = key == Self.boldKey ? !isEverywhere : styles[Self.boldKey] != nil
            let italic = key == Self.italicKey ? !isEverywhere : styles[Self.italicKey] != nil
            textStorage.setAttributes(attributes(bold: bold, italic: italic), range: part)
        }
        textStorage.endEditing()
        didChangeText()
    }

    // MARK: Behaviour

    /// Mon is written without spaces between words: a line may end after a syllable, but not inside one.
    func layoutManager(_ layoutManager: NSLayoutManager, shouldBreakLineByWordBeforeCharacterAt index: Int) -> Bool {
        Syllables.allowsBreak(before: index, in: string as NSString)
    }

    override func becomeFirstResponder() -> Bool {
        let isFirst = super.becomeFirstResponder()
        if isFirst { onFocus?() }
        return isFirst
    }

    /// Only letters come in: a style from another program would not fit.
    override func paste(_ sender: Any?) { pasteAsPlainText(sender) }
    override var readablePasteboardTypes: [NSPasteboard.PasteboardType] { [.string] }

    /// Whether the cursor is on the first or last line, where the arrow keys leave the paragraph.
    func isOnEdge(top: Bool) -> Bool {
        guard let layoutManager, let textStorage, textStorage.length > 0 else { return true }
        let place = selectedRange().location
        // The cursor after a final line break is on a line of its own.
        if place == textStorage.length, layoutManager.extraLineFragmentTextContainer != nil { return !top }
        let glyph = layoutManager.glyphIndexForCharacter(at: min(place, textStorage.length - 1))
        let line = layoutManager.lineFragmentRect(forGlyphAt: glyph, effectiveRange: nil)
        if top { return line.minY < 1 }
        return layoutManager.extraLineFragmentTextContainer == nil && line.maxY >= layoutManager.usedRect(for: textContainer!).maxY - 1
    }

    /// The height that the text needs in this width. SwiftUI asks for several widths before it takes one, so the lines on
    /// the screen get their own width back.
    func height(for width: Double) -> Double {
        guard let layoutManager, let textContainer else { return 0 }
        let shown = textContainer.size
        if shown.width != width { textContainer.size = CGSize(width: width, height: .greatestFiniteMagnitude) }
        defer { if frame.width > 0, frame.width != width { textContainer.size = CGSize(width: frame.width, height: shown.height) } }
        layoutManager.ensureLayout(for: textContainer)
        let least = paragraphStyle.minimumLineHeight
        return max(least, layoutManager.usedRect(for: textContainer).height).rounded(.up) + 2 * textContainerInset.height
    }
}
