import MonCore
import SwiftUI

/// Goes through the pages, and marks the ones that are correct.
struct CheckBar: View {
    let navigator: PageNavigator
    let editor: PageEditor
    @Environment(\.theme) private var theme
    @Environment(\.words) private var words

    private var document: BookDocument { navigator.document }
    private var isChecked: Bool { editor.page?.isChecked ?? false }

    var body: some View {
        HStack(spacing: 14) {
            Button(words[.previousPage], systemImage: "chevron.left") { navigator.step(by: -1) }.disabled(navigator.isFirst)
            VStack(alignment: .leading, spacing: 2) {
                Text(words[.page, document.number(of: editor.key)]).fontWeight(.medium)
                Text(editor.hasUnsavedChanges ? words[.saving] : document.checkedCount == document.keys.count ? words[.allChecked] : words[.stateCheck, document.checkedCount, document.keys.count])
                    .appFont(.caption)
                    .foregroundStyle(.secondary)
            }
            if let next = document.doubtful.first(where: { $0 != navigator.key }) {
                Button("\(words[.needsLook]) (\(words.digits(document.doubtful.count)))", systemImage: "eye") { navigator.go(to: next) }
                    .buttonStyle(.borderless)
                    .foregroundStyle(.gold)
            }
            Spacer(minLength: 0)
            Button(action: navigator.toggleChecked) {
                Label(words[isChecked ? .unmark : .markDone], systemImage: isChecked ? "checkmark.circle.badge.xmark" : "checkmark.circle.fill")
            }
            .buttonStyle(.borderedProminent)
            .tint(isChecked ? .gray : theme)
            .disabled(!navigator.canCheck)
            .hint(words[.markHint])
            Button(action: { navigator.step(by: 1) }) {
                HStack(spacing: 5) {
                    Text(words[.nextPage])
                    Image(systemName: "chevron.right").accessibilityHidden(true)
                }
            }
            .disabled(navigator.isLast)
        }
        .controlSize(.large)
        .padding(.horizontal, 16)
        .padding(.vertical, 10)
        .background(.bar)
    }
}
