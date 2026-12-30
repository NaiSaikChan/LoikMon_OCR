import MonCore
import SwiftUI

/// The four steps and the keyboard shortcuts.
struct HelpView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.words) private var words

    var body: some View {
        VStack(spacing: 0) {
            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    Text(words[.help]).appFont(.title).bold()
                    StepCard(number: 1, image: "plus.rectangle.on.folder", title: .stepAdd, text: .addExplained)
                    StepCard(number: 2, image: "square.grid.2x2", title: .stepPages, text: .pagesExplained)
                    StepCard(number: 3, image: "text.viewfinder", title: .stepCheck, text: .checkExplained)
                    StepCard(number: 4, image: "square.and.arrow.up", title: .stepExport, text: .exportExplained)
                    Text(words[.shortcuts]).appFont(.title3).bold().padding(.top, 8)
                    Grid(alignment: .leading, horizontalSpacing: 18, verticalSpacing: 9) {
                        row("⌘ ↩", .markDone)
                        row("⌘ ⌥ ↑ ↓", .keyPage)
                        row("⌘ Z   ⇧ ⌘ Z", .undo)
                        row("⌘ B   ⌘ I", .keyStyle)
                        row("⌘ F", .findButton)
                        row("⌘ D", .drawBlock)
                        row("↩ ↩", .keySplit)
                        row("⌫", .keyJoin)
                    }
                }
                .padding(24)
            }
            Divider()
            HStack {
                Spacer()
                Button(words[.close]) { dismiss() }.keyboardShortcut(.defaultAction)
            }
            .padding(14)
        }
        .frame(width: 560, height: 640)
        .background(.ground)
    }

    private func row(_ keys: String, _ what: Word) -> some View {
        GridRow {
            Text(keys).font(.system(.body, design: .rounded).weight(.semibold)).gridColumnAlignment(.trailing)
            Text(words[what])
        }
    }
}
