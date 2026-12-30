import Foundation
@testable import MonCore

/// Draws pages that hold only their number, as dark marks on white paper.
struct StandInSource: PageSource {
    var kind = SourceFile.Kind.pdf
    var pageCount = 12
    var blank: Set<Int> = []
    var damaged: Set<Int> = []
    var inside = 0

    func inspect(_ url: URL) async throws -> (kind: SourceFile.Kind, pageCount: Int) {
        if url.pathExtension == "txt" { throw ImportProblem.type }
        return (kind, pageCount)
    }

    /// The first pixel holds the number of the page, the second one whether it is a part.
    func picture(_ what: PagePicture) async throws -> RGBImage {
        if damaged.contains(what.page) { throw ImportProblem.damaged }
        var pixels = [UInt8](repeating: 255, count: 40 * 60 * 3)
        for i in 0..<900 { pixels[i * 3 + 3600] = 0; pixels[i * 3 + 3601] = 0; pixels[i * 3 + 3602] = 0 }
        pixels[0] = UInt8(what.page)
        pixels[1] = what.box == nil ? 0 : 1
        pixels[2] = UInt8(what.turn / 90)
        return RGBImage(width: 40, height: 60, pixels: pixels)
    }

    func smallPictures(of url: URL, pages: [Int]) async throws -> [Int: GrayImage] {
        Dictionary(uniqueKeysWithValues: pages.map { page in
            var pixels = [UInt8](repeating: 255, count: 700 * 1000)
            if !blank.contains(page) { for y in 400..<420 { for x in 100..<600 where (x * page) % 7 < 4 { pixels[y * 700 + x] = 0 } } }
            return (page, GrayImage(width: 700, height: 1000, pixels: pixels))
        })
    }

    func lettersInside(_ url: URL, page: Int, body: PageBody) async -> Int { inside }
}

/// Answers "page 3" for the picture of page 3.
actor StandInReader: PageReader {
    private(set) var groups: [Int] = []
    private(set) var isOpen = false
    var most = 100
    var answer: @Sendable (Int) -> String = { "<p>စာမျက်နှာ \($0)</p><p>second</p>" }
    var delay = Duration.zero
    var picture: PageBox?

    func show(_ picture: PageBox) { self.picture = picture }

    func set(most: Int = 100, delay: Duration = .zero, answer: (@Sendable (Int) -> String)? = nil) {
        (self.most, self.delay) = (most, delay)
        if let answer { self.answer = answer }
    }

    func open() async throws { isOpen = true }

    func read(_ images: [RGBImage], _ question: ModelQuestion) async throws -> [ModelReply] {
        if images.count > most { throw ReaderError.outOfMemory }
        if delay > .zero { try await Task.sleep(for: delay) }
        groups.append(images.count)
        return images.map { image in
            if question == .layout {
                let one = "{\"label\": \"Section-Header\", \"bbox\": \"100 100 900 200\", \"count\": 10}"
                let photo = picture.map { ", {\"label\": \"Image\", \"bbox\": \"\($0.x0) \($0.y0) \($0.x1) \($0.y1)\", \"count\": 0}" } ?? ""
                return ModelReply(text: "[\(one)\(photo), {\"label\": \"Text\", \"bbox\": \"100 300 900 400\", \"count\": 6}]", tokens: 40)
            }
            return ModelReply(text: image.pixels[1] == 1 ? "<p>drawn</p>" : answer(Int(image.pixels[0])), tokens: 20)
        }
    }

    func close() async { isOpen = false }
}

@MainActor
struct Workshop {
    let library: Library, reader = StandInReader(), service: ReadingService, source: StandInSource
    private let folder = FileManager.default.temporaryDirectory.appending(path: "loikmon-\(UUID().uuidString)")

    init(source: StandInSource = StandInSource()) throws {
        self.source = source
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        library = Library(folder: folder.appending(path: "library"))
        service = ReadingService(library: library, reader: reader, source: source, memory: 24 << 30) { "v5" }
    }

    func document(chosen: String = "") async throws -> BookDocument {
        let file = folder.appending(path: "ကျမ်း.pdf")
        try Data("%PDF-".utf8).write(to: file)
        let document = try library.create()
        try await library.add(file, to: document, source: source)
        if !chosen.isEmpty {
            var files = document.info.files
            files[0].chosen = chosen
            library.setFiles(files, of: document)
        }
        return document
    }

    /// The limit only ends a test that hangs. Finding the margins of a page takes seconds in a Debug build.
    func wait(_ what: String = "", until: () async -> Bool) async throws {
        let end = ContinuousClock.now + .seconds(60)
        while ContinuousClock.now < end {
            if await until() { return }
            try await Task.sleep(for: .milliseconds(10))
        }
        throw CocoaError(.featureUnsupported, userInfo: [NSLocalizedDescriptionKey: "Waited too long: \(what)"])
    }

    func read(_ document: BookDocument) async throws {
        service.start(document)
        try await wait("read") { document.info.state != .queued && service.activity == .idle }
    }

    func clean() { try? FileManager.default.removeItem(at: folder) }
}
