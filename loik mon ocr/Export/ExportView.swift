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
    /// Empty as long as it is the font of the screen.
    @AppStorage("exportFont") private var chosenFont = ""
    @State private var font = BundledFont.pyidaungsu.family
    @State private var book = BookDetails()
    @State private var scope = Scope.all
    @State private var fileName = ""
    @State private var isMaking = false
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
        .onDisappear { model.library.setBook(tidy, of: document) }
    }

    @ViewBuilder private var warnings: some View {
        let unchecked = keys.count { document.pages[$0].map { $0.again == nil && !$0.isChecked } ?? false }, waiting = document.waiting.count
        if unchecked > 0 || waiting > 0 && scope == .all {
            VStack(alignment: .leading, spacing: 5) {
                if unchecked > 0 { Label(words[.warnCheck, unchecked], systemImage: "eye") }
                if waiting > 0, scope == .all { Label(words[.warnWaiting, waiting], systemImage: "clock") }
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
                Text(words[.making])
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

    private func save() {
        model.editing.saveAll()
        model.library.setBook(tidy, of: document)
        let panel = NSSavePanel()
        panel.nameFieldStringValue = format.fileName(for: fileName)
        panel.allowedContentTypes = [UTType(filenameExtension: format.rawValue) ?? .data]
        panel.canCreateDirectories = true
        guard panel.runModal() == .OK, let url = panel.url else { return }
        fileName = url.deletingPathExtension().lastPathComponent
        (saved, problem, isMaking) = (nil, nil, true)
        Task {
            do {
                try await BookExporter(document: document, images: model.images, font: MonFont(family: font).forExport).write(keys, as: format, startsPages: startsPages, to: url)
                saved = url
            } catch BookExporter.Problem.noText {
                problem = words[.noText]
            } catch {
                problem = "\(words[.diskProblem]) \(error.localizedDescription)"
            }
            isMaking = false
        }
    }
}
