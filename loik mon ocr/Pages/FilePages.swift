import MonCore
import SwiftUI

/// The pages of one file.
struct FilePages: View {
    let document: BookDocument
    let file: SourceFile
    @Binding var isUnfinished: Bool
    @Environment(AppModel.self) private var model
    @Environment(\.words) private var words
    @State private var choosesSome = false
    @State private var range = ""
    @State private var chosen: Set<Int> = []
    @State private var last: Int?
    @State private var isRemoving = false

    private var place: Int { document.info.files.firstIndex { $0.id == file.id } ?? 0 }
    private var isBadRange: Bool { choosesSome && !range.trimmed.isEmpty && PageRange.pages(in: range, of: file.pageCount) == nil }

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            header
            if file.kind == .pdf && file.pageCount > 1 {
                HStack(spacing: 14) {
                    Picker(words[.whichPages], selection: $choosesSome) {
                        Text(words[.allPages]).tag(false)
                        Text(words[.somePages]).tag(true)
                    }
                    .pickerStyle(.segmented)
                    .labelsHidden()
                    .fixedSize()
                    if choosesSome {
                        TextField(words[.pageNumbers], text: $range, prompt: Text(words[.rangeHint]))
                            .textFieldStyle(.roundedBorder)
                            .frame(maxWidth: 260)
                            .onChange(of: range, readRange)
                        Text(words[.pages, chosen.count]).foregroundStyle(.secondary)
                    }
                }
                if choosesSome {
                    Text(isBadRange ? words[.rangeBad, file.pageCount] : words[.pickHint])
                        .appFont(.callout)
                        .foregroundStyle(isBadRange ? AnyShapeStyle(.red) : AnyShapeStyle(.secondary))
                }
            }
            tiles
        }
        .padding(18)
        .background(.background, in: .rect(cornerRadius: 12))
        .onAppear {
            choosesSome = !file.chosen.isEmpty
            range = file.chosen
            chosen = choosesSome ? Set(file.chosenPages) : []
        }
        .onChange(of: choosesSome, save)
    }

    private var header: some View {
        HStack(spacing: 10) {
            Image(systemName: file.kind == .pdf ? "book.closed" : "photo").foregroundStyle(.tint).accessibilityHidden(true)
            Text(file.name).font(AppFont.font(.headline, .mon)).fontWeight(.semibold).lineLimit(1).truncationMode(.middle)
            Text(words[.pages, file.pageCount]).foregroundStyle(.secondary)
            Spacer()
            if document.info.files.count > 1 {
                Button(words[.earlier], systemImage: "arrow.up") { move(by: -1) }.disabled(place == 0).help(words[.earlier])
                Button(words[.later], systemImage: "arrow.down") { move(by: 1) }.disabled(place == document.info.files.count - 1).help(words[.later])
                Button(words[.removeFile], systemImage: "trash") { isRemoving = true }.help(words[.removeFile])
            }
        }
        .labelStyle(.iconOnly)
        .buttonStyle(.borderless)
        .confirmationDialog(words[.removeFileAsk], isPresented: $isRemoving) {
            Button(words[.removeFile], role: .destructive) {
                isUnfinished = false
                model.library.remove(file, from: document)
            }
            Button(words[.cancel], role: .cancel) {}
        } message: {
            Text(words[.removeFileWhy])
        }
    }

    @ViewBuilder private var tiles: some View {
        if choosesSome || file.pageCount == 1 {
            // A long book scrolls in its own space, so that the other files stay in reach.
            ScrollView {
                LazyVGrid(columns: [GridItem(.adaptive(minimum: 104, maximum: 130), spacing: 14)], spacing: 14) {
                    ForEach(1...file.pageCount, id: \.self) { page in
                        PageTile(
                            what: document.picture(of: page, in: file), number: page, isChosen: !choosesSome || chosen.contains(page),
                            isRead: document.pages[PageKey(file: file.id, page: page)] != nil, choose: choosesSome ? { choose(page) } : nil, turn: { turn(page) })
                    }
                }
                .padding(4)
            }
            .frame(height: file.pageCount == 1 ? 190 : min(520, 180 * Double((file.pageCount + 6) / 7)))
        }
    }

    // MARK: Changes

    private func choose(_ page: Int) {
        if NSEvent.modifierFlags.contains(.shift), let last {
            chosen.formUnion(min(last, page)...max(last, page))
        } else if !chosen.insert(page).inserted {
            chosen.remove(page)
        }
        last = page
        range = PageRange.text(for: chosen.sorted())
        save()
    }

    /// The user typed page numbers.
    private func readRange() {
        let pages = range.trimmed.isEmpty ? [] : PageRange.pages(in: range, of: file.pageCount)
        guard let pages, Set(pages) != chosen else { return }
        chosen = Set(pages)
        save()
    }

    private func save() {
        isUnfinished = choosesSome && chosen.isEmpty
        guard !isUnfinished else { return }
        change { $0.chosen = choosesSome ? PageRange.text(for: chosen.sorted()) : "" }
    }

    private func turn(_ page: Int) {
        change {
            let new = (($0.turns[page] ?? 0) + 90) % 360
            $0.turns[page] = new == 0 ? nil : new
        }
    }

    private func move(by step: Int) {
        var files = document.info.files
        files.swapAt(place, place + step)
        model.library.setFiles(files, of: document)
    }

    private func change(_ body: (inout SourceFile) -> Void) {
        var files = document.info.files
        guard files.indices.contains(place) else { return }
        body(&files[place])
        model.library.setFiles(files, of: document)
    }
}
