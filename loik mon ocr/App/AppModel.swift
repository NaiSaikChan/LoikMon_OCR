import Foundation
import MonCore
import MonEngine
import Observation

/// Everything that the windows of the app share.
@Observable
final class AppModel {
    /// The two steps of a document that fill the window. Adding files comes before them, and export is a sheet.
    enum Step: Hashable { case pages, check }

    let library: Library
    let reading: ReadingService
    let models: ModelStore
    let images = PageImages()
    let editing: EditingSession
    private let source = PageRenderer()
    @ObservationIgnored private var pressure: DispatchSourceMemoryPressure?
    @ObservationIgnored private var awake: (any NSObjectProtocol)?

    /// The document in the window, or nil for the start page.
    var selection: BookDocument.ID? {
        didSet { if selection != oldValue { selectionChanged() } }
    }
    var step = Step.pages
    var isExporting = false
    /// What is open to the right of the text.
    var panel: SidePanel?
    var isPanelOpen: Bool {
        get { panel != nil }
        set { if !newValue { panel = nil } }
    }
    var isShowingHelp = false
    /// The document that the user wants to delete, until they confirm it.
    var toDelete: BookDocument?
    var alert: AppAlert?
    var language: AppLanguage {
        didSet {
            UserDefaults.standard.set(language.rawValue, forKey: Self.languageKey)
            menuFont.use(language)
        }
    }
    /// The size of the letters in the text of a page.
    var textSize: Double {
        didSet { UserDefaults.standard.set(textSize, forKey: Self.textSizeKey) }
    }

    /// The font of the text of books: one of the app, or one of this Mac.
    var textFont: String {
        didSet { UserDefaults.standard.set(textFont, forKey: Self.textFontKey) }
    }
    /// The color of buttons and selections. Nil is the one of the app.
    var theme: ThemeColor? {
        didSet { UserDefaults.standard.set(theme?.hex, forKey: Self.themeKey) }
    }
    let fonts = InstalledFonts()
    private let menuFont = MenuFont()
    /// Whether to look for a new model once a day.
    var looksForModels: Bool {
        didSet { UserDefaults.standard.set(looksForModels, forKey: Self.looksKey) }
    }
    @ObservationIgnored private var navigators: [BookDocument.ID: PageNavigator] = [:]

    private static let languageKey = "language", looksKey = "looksForModels", textSizeKey = "textSize", textFontKey = "textFont", speedKey = "secondsPerPage", themeKey = "themeColor"
    static let textSizes = 13.0...34.0

    init() {
        let folder = URL.applicationSupportDirectory.appending(path: "LoikMonOCR")
        let settings = UserDefaults.standard
        language = settings.string(forKey: Self.languageKey).flatMap(AppLanguage.init) ?? .preferred(by: Locale.preferredLanguages)
        textSize = settings.object(forKey: Self.textSizeKey) as? Double ?? 18

        textFont = settings.string(forKey: Self.textFontKey) ?? BundledFont.pyidaungsu.family
        theme = settings.string(forKey: Self.themeKey).flatMap(ThemeColor.init(hex:))
        looksForModels = settings.object(forKey: Self.looksKey) as? Bool ?? true

        let models = ModelStore(
            folder: folder.appending(path: "Models"), check: { try ModelFiles.check(config: $0) }, convert: { try ModelFiles.convert(from: $0, to: $1) })
        let library = Library(folder: folder.appending(path: "Library"))
        // The model may keep some memory for its next step, but not on a Mac that has little.
        let reader = MLXPageReader(spare: SystemMemory.isSmall ? 256 << 20 : 2 << 30) { await models.currentFolder }
        let reading = ReadingService(
            library: library, reader: reader, source: source,
            secondsPerPage: settings.object(forKey: Self.speedKey) as? Double ?? ReadingService.usualSeconds
        ) { models.current?.name ?? "" }
        (self.library, self.models, self.reading) = (library, models, reading)
        editing = EditingSession(library: library, reading: reading)
        reading.onMeasured = { UserDefaults.standard.set($0, forKey: Self.speedKey) }
        models.onChange = { await reading.close() }
        AppFont.register()
    }

    var document: BookDocument? { library.documents.first { $0.id == selection } }

    func start() async {
        menuFont.use(language)
        watchMemory()
        await library.load()
        if looksForModels { await models.lookForUpdateIfDue() }
        // The Mac must not sleep while a book is read.
        while !Task.isCancelled {
            keepAwake(reading.activity != .idle)
            try? await Task.sleep(for: .seconds(2))
        }
    }

    private func keepAwake(_ yes: Bool) {
        if yes, awake == nil {
            awake = ProcessInfo.processInfo.beginActivity(options: [.userInitiated, .idleSystemSleepDisabled], reason: "Reading pages")
        } else if !yes, let activity = awake {
            ProcessInfo.processInfo.endActivity(activity)
            awake = nil
        }
    }

    private func watchMemory() {
        guard pressure == nil else { return }
        let source = DispatchSource.makeMemoryPressureSource(eventMask: [.critical], queue: .main)
        source.setEventHandler { [reading, images] in
            MainActor.assumeIsolated {
                reading.memoryIsShort()
                images.forget()
            }
        }
        source.resume()
        pressure = source
    }

    private func selectionChanged() {
        editing.saveAll()
        reading.watched = selection
        panel = nil
        step = (document?.info.state ?? .new) == .new ? .pages : .check
    }

    // MARK: What the user does

    /// Adds files to a document, or to a new one.
    func add(_ urls: [URL], to old: BookDocument? = nil) async {
        guard !urls.isEmpty else { return }
        var document = old
        for url in urls {
            let isOpened = url.startAccessingSecurityScopedResource()
            defer { if isOpened { url.stopAccessingSecurityScopedResource() } }
            do {
                // Several pictures belong together, but each PDF is a book of its own.
                if old == nil, document != nil, url.pathExtension.lowercased() == "pdf" { document = nil }
                let target = try document ?? library.create()
                do {
                    try await library.add(url, to: target, source: source)
                    document = target
                } catch {
                    if target.info.files.isEmpty { library.delete(target) }
                    throw error
                }
            } catch {
                alert = AppAlert(.fileProblem, url.lastPathComponent, why: error)
            }
        }
        if old == nil, let document { selection = document.id }
    }

    /// Remembers the open page of each document as long as the app runs.
    func navigator(for document: BookDocument) -> PageNavigator {
        if let navigator = navigators[document.id] { return navigator }
        let navigator = PageNavigator(document, library: library, session: editing)
        navigators[document.id] = navigator
        return navigator
    }

    func startReading(_ document: BookDocument) {
        reading.start(document)
        step = .check
    }

    func delete(_ document: BookDocument) {
        if selection == document.id { selection = nil }
        editing.forget(document)
        navigators[document.id] = nil
        library.delete(document)
    }

}
