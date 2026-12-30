import MonCore
import SwiftUI

/// A question or a problem, in the font of the app. Dialogs of macOS always use the system's font.
struct DialogView: View {
    let title: String
    let message: String
    /// The button that does it. Nil when there is nothing to decide.
    var confirm: String?
    var isDestructive = true
    var action: () -> Void = {}
    @Environment(\.theme) private var theme
    @Environment(\.dismiss) private var dismiss
    @Environment(\.words) private var words

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(title).appFont(.title3).bold()
            if !message.isEmpty { Text(message).foregroundStyle(.secondary).textSelection(.enabled) }
            HStack {
                Spacer()
                if let confirm {
                    Button(words[.cancel], role: .cancel) { dismiss() }.keyboardShortcut(.cancelAction)
                    Button(confirm) {
                        dismiss()
                        action()
                    }
                    .buttonStyle(.borderedProminent)
                    .tint(isDestructive ? .red : theme)
                } else {
                    Button(words[.close]) { dismiss() }.keyboardShortcut(.defaultAction)
                }
            }
            .controlSize(.large)
            .padding(.top, 6)
        }
        .fixedSize(horizontal: false, vertical: true)
        .padding(22)
        .frame(width: 420)
    }
}
