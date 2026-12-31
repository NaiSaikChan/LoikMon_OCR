import MonCore
import SwiftUI

/// One paragraph, table or picture, with what can be done with it.
struct ParagraphRow: View {
    let editor: PageEditor
    let block: EditorBlock
    let page: PagePicture?
    @Environment(AppModel.self) private var model
    @Environment(\.words) private var words
    @State private var isHovered = false
    @State private var isTableAsText = false

    private var isSelected: Bool { editor.selection == block.id }
    private var number: Int { 1 + (editor.index(of: block.id) ?? 0) }
    private var rows: [[String]]? { isTableAsText ? nil : TextTable.rows(of: block.content.text) }

    var body: some View {
        HStack(alignment: .top, spacing: 6) {
            Group {
                if block.isBeingRead {
                    HStack(spacing: 10) {
                        ProgressView().controlSize(.small)
                        Text(words[model.reading.activity == .openingModel ? .blockLoading : model.reading.activity == .readingBlock ? .blockReading : .blockWaiting])
                            .foregroundStyle(.secondary)
                    }
                    .padding(.vertical, 10)
                } else if block.content.isPicture {
                    PictureRow(page: page, box: block.content.place.boxes[0]) { editor.selection = block.id }
                } else if let rows {
                    TableGrid(editor: editor, block: block, rows: rows)
                } else {
                    VStack(alignment: .leading, spacing: 0) {
                        if let mark = block.content.place.chapter { ChapterBadge(mark: mark).padding(.top, 6) }
                        field
                    }
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            menu
        }
        .padding(.leading, 14)
        .padding(.trailing, 4)
        .padding(.vertical, 4)
        .background(isSelected ? AnyShapeStyle(.tint.opacity(0.06)) : isHovered ? AnyShapeStyle(.quinary) : AnyShapeStyle(.clear), in: .rect(cornerRadius: 8))
        .overlay(alignment: .leading) {
            if isSelected { Capsule().fill(.tint).frame(width: 3).padding(.vertical, 6).padding(.leading, 3) }
        }
        .onHover { isHovered = $0 }
        .id(block.id)
    }

    private var field: some View {
        ParagraphField(
            text: block.content.text, label: words[.paragraph, number], font: model.textFont, size: model.textSize, isHeading: block.content.isHeading, isEditable: editor.isEditable,
            cursor: editor.cursor?.block == block.id ? editor.cursor : nil,
            onChange: { editor.setText($0, of: block.id) },
            onFocus: { if !isSelected { editor.selection = block.id } },
            onKey: pressed)
            .overlay(alignment: .topLeading) {
                if block.content.text.isEmpty {
                    Text(words[.typeHere]).foregroundStyle(.tertiary).padding(.top, 6).allowsHitTesting(false).accessibilityHidden(true)
                }
            }
    }

    private func pressed(_ key: ParagraphKey) -> Bool {
        switch key {
        case .newLine(let place): editor.returnPressed(in: block.id, at: place)
        case .backspaceAtStart: editor.backspaceAtStart(of: block.id)
        case .up, .tab(isBack: true): editor.moveCursor(from: block.id, by: -1)
        case .down, .tab(isBack: false): editor.moveCursor(from: block.id, by: 1)
        }
    }

    private var menu: some View {
        Menu(block.content.isPicture ? words[.picture] : words[.paragraph, number], systemImage: "ellipsis") {
            if block.content.isPicture {
                Button(words[.readPicture], systemImage: "text.viewfinder") { editor.draw(block.content.place.boxes[0]) }
            } else if TextTable.rows(of: block.content.text) != nil {
                Toggle(words[.asText], isOn: $isTableAsText)
            } else {
                Button(words[.heading], systemImage: block.content.isHeading ? "checkmark" : "textformat.size") { editor.toggleHeading(block.id) }
                Button(words[.chapterHere], systemImage: block.content.place.chapter == nil ? "bookmark" : "checkmark") { editor.toggleChapter(block.id) }
            }
            if !block.content.isPicture {
                Button(words[.joinPrevious], systemImage: "arrow.up.to.line") { editor.join(block.id) }.disabled(!editor.canJoin(block.id))
            }
            Divider()
            Button(words[.moveUp], systemImage: "arrow.up") { editor.move(block.id, by: -1) }.disabled(number == 1)
            Button(words[.moveDown], systemImage: "arrow.down") { editor.move(block.id, by: 1) }.disabled(number == editor.blocks.count)
            Divider()
            Button(words[.removeParagraph], systemImage: "trash", role: .destructive) { editor.remove(block.id) }
        }
        .labelStyle(.iconOnly)
        .menuStyle(.button)
        .buttonStyle(.borderless)
        .menuIndicator(.hidden)
        .fixedSize()
        .padding(.top, 8)
        .opacity(isHovered || isSelected ? 1 : 0)
        .disabled(!editor.isEditable || block.isBeingRead)
    }
}
