import MonCore
import SwiftUI

/// Finds a text on all pages, and corrects the same mistake everywhere at once.
struct FindView: View {
    let document: BookDocument
    let navigator: PageNavigator?
    @Environment(AppModel.self) private var model
    @Environment(\.words) private var words
    @State private var what = ""
    @State private var by = ""
    @State private var found: [Library.Found] = []
    @State private var replaced: Int?
    @FocusState private var isTyping: Bool

    private var count: Int { found.reduce(0) { $0 + $1.count } }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text(words[.findTitle]).appFont(.headline).fontWeight(.semibold)
                Spacer()
                Button(words[.close], systemImage: "xmark") { model.isFinding = false }.labelStyle(.iconOnly).buttonStyle(.borderless)
            }
            Text(words[.findHint]).appFont(.callout).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
            TextField(words[.find], text: $what).focused($isTyping)
            TextField(words[.replaceWith], text: $by)
            HStack {
                if let replaced {
                    Text(replaced == 0 ? words[.replacedNone] : words[.replaced, replaced])
                    if model.library.canUndoReplacing(in: document) { Button(words[.undoIt], action: undo).buttonStyle(.link) }
                } else if !what.isEmpty {
                    Text(found.isEmpty ? words[.foundNone] : words[.found, count, found.count]).foregroundStyle(.secondary)
                }
                Spacer(minLength: 0)
                Button(words[.replaceAll, count], action: replace).disabled(count == 0 || what == by)
            }
            .appFont(.callout)
            List(found) { item in
                Button { open(item) } label: { FoundRow(item: item, number: document.number(of: item.id)) }.buttonStyle(.plain)
            }
            .listStyle(.plain)
            .scrollContentBackground(.hidden)
        }
        .textFieldStyle(.roundedBorder)
        .padding(14)
        .onAppear { isTyping = true }
        .task(id: what) {
            replaced = nil
            try? await Task.sleep(for: .milliseconds(200))
            if !Task.isCancelled { search() }
        }
        .onExitCommand { model.isFinding = false }
    }

    private func search() {
        model.editing.saveAll()
        found = what.isEmpty ? [] : model.library.find(what, in: document)
    }

    private func replace() {
        model.editing.saveAll()
        replaced = model.library.replace(what, with: by, in: document)
        changed()
    }

    private func undo() {
        model.library.undoReplacing(in: document)
        replaced = nil
        changed()
    }

    private func changed() {
        model.editing.pagesChanged(of: document)
        search()
    }

    private func open(_ item: Library.Found) {
        navigator?.go(to: item.id)
        navigator?.editor?.select(what)
    }
}
