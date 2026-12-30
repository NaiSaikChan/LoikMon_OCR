import MonCore
import SwiftUI

/// A table whose cells can be corrected one by one.
struct TableGrid: View {
    let editor: PageEditor
    let block: EditorBlock
    let rows: [[String]]
    @Environment(AppModel.self) private var model
    @Environment(\.words) private var words

    var body: some View {
        VStack(spacing: 0) {
            ForEach(rows.indices, id: \.self) { row in
                HStack(alignment: .top, spacing: 0) {
                    ForEach(rows[row].indices, id: \.self) { column in
                        ParagraphField(
                            text: rows[row][column], label: "\(words.digits(row + 1)), \(words.digits(column + 1))", font: model.textFont,
                            size: model.textSize * 0.9,
                            isEditable: editor.isEditable,
                            onChange: { editor.setCell($0, row: row, column: column, of: block.id) },
                            onFocus: { if editor.selection != block.id { editor.selection = block.id } },
                            onKey: pressed)
                            .padding(.horizontal, 7)
                            .padding(.vertical, 2)
                            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
                            .overlay(alignment: .trailing) { if column < rows[row].count - 1 { Divider() } }
                    }
                }
                .fixedSize(horizontal: false, vertical: true)
                if row < rows.count - 1 { Divider() }
            }
        }
        .overlay { RoundedRectangle(cornerRadius: 5).strokeBorder(.separator) }
        .padding(.vertical, 4)
    }

    /// A cell has one line: Return goes on to the next cell, like Tab.
    private func pressed(_ key: ParagraphKey) -> Bool {
        switch key {
        case .newLine, .tab(isBack: false): NSApp.keyWindow?.selectNextKeyView(nil)
        case .tab(isBack: true): NSApp.keyWindow?.selectPreviousKeyView(nil)
        case .backspaceAtStart, .up, .down: return false
        }
        return true
    }
}
