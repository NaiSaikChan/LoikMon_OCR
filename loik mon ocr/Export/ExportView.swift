import MonCore
import SwiftUI
import UniformTypeIdentifiers

/// Chooses the kind of file, its name, the cover, and what the book says about itself.
struct ExportView: View {
    enum Scope: Hashable { case all, checked, open }

    let document: BookDocument
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    @Environment(\.words) private var words
    @AppStorage("exportFormat") private var format = ExportFormat.word
    @AppStorage("exportStartsPages") private var startsPages = false
    @AppStorage("exportPictures") private var withPictures = true
    /// Empty as long as it is the font of the screen.
    @AppStorage("exportFont") private var chosenFont = ""
    @State private var font = BundledFont.pyidaungsu.family
    @State private var book = BookDetails()
    @State private var scope = Scope.all
    @State private var fileName = ""
    @State private var isMaking = false
    @State private var making: Task<Void, Never>?
    /// Runs while the model looks for pictures on the last pages.
    @State private var looking: Task<Void, Never>?
    /// Pages on which nobody has looked for pictures.
    @State private var missed = 0
    @State private var saved: URL?
    @State private var problem: String?

    private var keys: [PageKey] {
        switch scope {
        case .all: document.keys
        case .checked: document.keys.filter { document.pages[$0]?.isChecked ?? false }
        case .open: [model.navigator(for: document).key].compactMap(\.self)
        }
    }
    private var hasBadYear: Bool { !book.year.trimmed.isEmpty && BookDetails.year(from: book.year) == nil }

    var body: some View {
        VStack(spacing: 0) {
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    VStack(alignment: .leading, spacing: 4) {
                        Text(words[.exportTitle]).appFont(.title).bold()
                        Text(words[.textOnly]).appFont(.callout).foregroundStyle(.secondary)
                    }
                    HStack(spacing: 12) {
                        ForEach(ExportFormat.allCases) { FormatCard(format: $0, isChosen: $0 == format, choose: choose) }
                    }
                    warnings
                    HStack(alignment: .top, spacing: 20) {
                        if format != .text { CoverPicker(document: document, cover: $book.cover) }
                        details
                    }
                }
                .padding(24)
            }
            Divider()
            footer
        }
        .frame(width: 760, height: 660)
        .background(.ground)
        .onAppear {
            book = document.info.book
            if book.title.isEmpty { book.title = document.info.title }
            fileName = document.title
            font = chosenFont.isEmpty ? model.textFont : chosenFont
        }
        .onDisappear {
            looking?.cancel()
            making?.cancel()
            model.library.setBook(tidy, of: document)
        }
    }

    @ViewBuilder private var warnings: some View {
        let unchecked = keys.count { document.pages[$0].map { $0.again == nil && !$0.isChecked } ?? false }, waiting = document.waiting.count
        if unchecked > 0 || waiting > 0 && scope == .all || missed > 0 {
            VStack(alignment: .leading, spacing: 5) {
                if unchecked > 0 { Label(words[.warnCheck, unchecked], systemImage: "eye") }
                if waiting > 0, scope == .all { Label(words[.warnWaiting, waiting], systemImage: "clock") }
                if missed > 0 { Label(words[.picturesMissing, missed], systemImage: "photo") }
            }
            .appFont(.callout)
            .foregroundStyle(.gold)
        }
    }

    private var details: some View {
        Form {
            TextField(words[.bookTitle], text: $book.title)
            if format != .text {
                TextField(words[.author], text: $book.author, prompt: Text(words[.optional]))
                Picker(words[.bookLanguage], selection: $book.language) {
                    Text(words[.mon]).tag(BookDetails.Language.mon)
                    Text(words[.burmese]).tag(BookDetails.Language.burmese)
                    Text(words[.english]).tag(BookDetails.Language.english)
                }
                TextField(words[.year], text: $book.year, prompt: Text(words[.yearHint]))
                if hasBadYear { Text(words[.yearWrong]).appFont(.callout).foregroundStyle(.red) }
            }
            if format != .text {
                FontPicker(family: $font).onChange(of: font) { chosenFont = font == model.textFont ? "" : font }
                if let fontNote { Text(words[fontNote]).appFont(.callout).foregroundStyle(.gold) }
            }
            Picker(words[.whichPages], selection: $scope) {
                Text(words[.exportAll, document.readCount]).tag(Scope.all)
                if document.checkedCount > 0 { Text(words[.exportChecked, document.checkedCount]).tag(Scope.checked) }
                if model.step == .check { Text(words[.exportThis]).tag(Scope.open) }
            }
            if format != .text { Toggle(words[.withPictures], isOn: $withPictures) }
            if format != .epub { Toggle(words[format == .text ? .addPageNumbers : .newPages], isOn: $startsPages) }
        }
        .formStyle(.grouped)
        .scrollContentBackground(.hidden)
        .scrollDisabled(true)
        .fixedSize(horizontal: false, vertical: true)
        .background(.background, in: .rect(cornerRadius: 12))
    }

    /// What the user should know about the font. A PDF has the letters inside, whatever the font is.
    private var fontNote: Word? {
        let export = MonFont(family: font).forExport
        if !export.hasMon { return .fontNoMon }
        return export.file == nil && format != .pdf ? .fontNotInside : nil
    }

    private var footer: some View {
        HStack(spacing: 12) {
            if isMaking {
                ProgressView().controlSize(.small)
                if looking != nil {
                    Text(words[.lookingForPictures, model.reading.withoutPictures(keys, of: document).count])
                    Button(words[.skipPictures]) { looking?.cancel() }
                } else {
                    Text(words[.making])
                }
            } else if let saved {
                Label(words[.exported], systemImage: "checkmark.circle.fill").foregroundStyle(.leaf)
                Text(saved.lastPathComponent).lineLimit(1).truncationMode(.middle)
                Button(words[.reveal]) { NSWorkspace.shared.activateFileViewerSelecting([saved]) }
                Button(words[.open]) { NSWorkspace.shared.open(saved) }
            } else if let problem {
                Text(problem).foregroundStyle(.red).lineLimit(2)
            }
            Spacer()
            Button(words[.close], role: .cancel) { dismiss() }.keyboardShortcut(.cancelAction)
            Button(words[.save] + "…", systemImage: "square.and.arrow.down", action: save)
                .buttonStyle(.borderedProminent)
                .keyboardShortcut(.defaultAction)
                .disabled(isMaking || hasBadYear || keys.isEmpty)
        }
        .padding(16)
        .background(.bar)
    }

    // MARK: Making the file

    private func choose(_ new: ExportFormat) {
        format = new
        saved = nil
    }

    private var tidy: BookDetails {
        var book = book
        (book.title, book.author, book.year) = (book.title.trimmed, book.author.trimmed, BookDetails.year(from: book.year) ?? "")
        return book
    }

    /// The model looks for pictures after it has read all pages, so it may not be done yet.
    private func findPictures(_ keys: [PageKey]) async throws {
        if !model.reading.withoutPictures(keys, of: document).isEmpty {
            let task = Task { await model.reading.findPictures(keys, of: document) }
            looking = task
            await task.value
            looking = nil
        }
        try Task.checkCancellation()
        missed = model.reading.withoutPictures(keys, of: document).count
    }

    private func save() {
        model.editing.saveAll()
        model.library.setBook(tidy, of: document)
        let panel = NSSavePanel()
        panel.nameFieldStringValue = format.fileName(for: fileName)
        panel.allowedContentTypes = [UTType(filenameExtension: format.rawValue) ?? .data]
        panel.canCreateDirectories = true
        guard panel.runModal() == .OK, let url = panel.url else { return }
        fileName = url.deletingPathExtension().lastPathComponent
        (saved, problem, missed, isMaking) = (nil, nil, 0, true)
        let keys = keys, format = format, withPictures = withPictures && format != .text
        making = Task {
            do {
                if withPictures { try await findPictures(keys) }
                try await BookExporter(document: document, images: model.images, font: MonFont(family: font).forExport).write(keys, as: format, startsPages: startsPages, withPictures: withPictures, to: url)
                saved = url
            } catch is CancellationError {
            } catch BookExporter.Problem.noText {
                problem = words[.noText]
            } catch {
                problem = "\(words[.diskProblem]) \(error.localizedDescription)"
            }
            isMaking = false
        }
    }
}
