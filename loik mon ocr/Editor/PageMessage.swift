import MonCore
import SwiftUI

/// Tells what is special about this page, above its text.
struct PageMessage: View {
    let navigator: PageNavigator
    let editor: PageEditor
    @Environment(AppModel.self) private var model
    @Environment(\.words) private var words

    var body: some View {
        if let page = editor.page, page.again == nil {
            if page.status == .failed {
                message(words[.failedPage], "exclamationmark.triangle.fill", .red) {
                    if editor.blocks.isEmpty { Button(words[.typeHere], action: editor.clear) }
                }
            } else if page.status == .blank, !page.isEdited {
                message(words[.blankPage], "doc", .secondary)
            } else if !page.isChecked, let warning = page.warning {
                message(words[Self.word(for: warning)], "eye.fill", .gold)
            }
        } else {
            VStack(spacing: 12) {
                if isReadingNow { ProgressView() } else { Image(systemName: "clock").font(.largeTitle).foregroundStyle(.tertiary) }
                Text(words[editor.page == nil ? .waitingPage : .waitingAgain]).appFont(.title3)
                if editor.page == nil {
                    Text(words[.waitingDraw]).foregroundStyle(.secondary).multilineTextAlignment(.center)
                }
            }
            .frame(maxWidth: 380)
            .padding(.vertical, 60)
            .frame(maxWidth: .infinity)
        }
    }

    private var isReadingNow: Bool { model.reading.documentID == navigator.document.id && model.reading.activity == .reading }

    private static func word(for warning: Page.Warning) -> Word {
        switch warning {
        case .repeats: .badRepeats
        case .tooLong: .badLong
        case .missing: .badMissing
        }
    }

    private func message(_ text: String, _ image: String, _ color: Color, @ContentBuilder button: () -> some View = { EmptyView() }) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 10) {
            Image(systemName: image).foregroundStyle(color).accessibilityHidden(true)
            Text(text).fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 0)
            button()
        }
        .appFont(.callout)
        .padding(12)
        .background(color.opacity(0.10), in: .rect(cornerRadius: 9))
        .padding(.bottom, 8)
    }
}
