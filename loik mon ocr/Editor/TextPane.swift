import MonCore
import SwiftUI

/// The text of the page, paragraph by paragraph.
struct TextPane: View {
    let navigator: PageNavigator
    let editor: PageEditor
    @Environment(AppModel.self) private var model
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        VStack(spacing: 0) {
            TextTools(navigator: navigator, editor: editor)
            Divider()
            ScrollViewReader { scroll in
                ScrollView {
                    VStack(alignment: .leading, spacing: 4) {
                        PageMessage(navigator: navigator, editor: editor)
                        ForEach(editor.blocks) { block in
                            ParagraphRow(editor: editor, block: block, page: navigator.document.picture(of: editor.key))
                        }
                    }
                    .padding(.horizontal, 14)
                    .padding(.vertical, 14)
                    .frame(maxWidth: 860)
                    .frame(maxWidth: .infinity)
                }
                .id(editor.key)
                .onChange(of: editor.selection) { _, new in
                    guard let new else { return }
                    withAnimation(reduceMotion ? nil : .smooth) { scroll.scrollTo(new) }
                }
            }
        }
        .background(Color(nsColor: .textBackgroundColor))
        .overlay(alignment: .bottom) { NoticeBar(editor: editor) }
    }
}
