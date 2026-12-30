import AppKit
import MonCore
import PDFKit
import Testing
@testable import loik_mon_ocr

@Suite("Drawing pages")
struct RenderingTests {
    /// A PDF page that is black in its upper left quarter, and turned by its own setting.
    private func file(rotation: Int = 0) throws -> URL {
        let url = URL.temporaryDirectory.appending(path: "\(UUID().uuidString).pdf")
        var box = CGRect(x: 0, y: 0, width: 200, height: 400)
        let context = try #require(CGContext(url as CFURL, mediaBox: &box, nil))
        context.beginPDFPage(nil)
        context.fill(CGRect(x: 0, y: 200, width: 100, height: 200))
        context.endPDFPage()
        context.closePDF()
        guard rotation != 0 else { return url }
        let document = try #require(PDFDocument(url: url))
        document.page(at: 0)?.rotation = rotation
        document.write(to: url)
        return url
    }

    private func isDark(_ image: RGBImage, _ x: Double, _ y: Double) -> Bool {
        image.pixels[3 * (Int(y * Double(image.height)) * image.width + Int(x * Double(image.width)))] < 100
    }

    @Test("A page has two million pixels, the right way up")
    func whole() async throws {
        let image = try await PageRenderer().picture(PagePicture(url: file(), kind: .pdf, page: 1))
        #expect((image.width, image.height) == (1000, 2000))
        #expect(isDark(image, 0.25, 0.25) && !isDark(image, 0.75, 0.25) && !isDark(image, 0.25, 0.75))
    }

    @Test("The page's own rotation, the user's turn and the parts of a page")
    func turned() async throws {
        let renderer = PageRenderer()
        let rotated = try await renderer.picture(PagePicture(url: file(rotation: 90), kind: .pdf, page: 1))
        #expect((rotated.width, rotated.height) == (2000, 1000))
        #expect(isDark(rotated, 0.75, 0.25) && !isDark(rotated, 0.25, 0.25))

        let turned = try await renderer.picture(PagePicture(url: file(), kind: .pdf, page: 1, turn: 90))
        #expect(turned == rotated || isDark(turned, 0.75, 0.25) && !isDark(turned, 0.25, 0.25))

        let shown = try await renderer.image(of: PagePicture(url: file(), kind: .pdf, page: 1, turn: 90), size: .width(400))
        #expect((shown.width, shown.height) == (400, 200))

        let body = try await renderer.picture(PagePicture(url: file(), kind: .pdf, page: 1, body: PageBody(top: 0.5, bottom: 1)))
        #expect((body.width, body.height) == (1000, 1000))
        #expect(!isDark(body, 0.25, 0.25))

        let box = try await renderer.picture(PagePicture(url: file(), kind: .pdf, page: 1, box: PageBox(0, 0, 500, 500)))
        #expect((box.width, box.height) == (500, 1000))
        #expect(isDark(box, 0.1, 0.1) && isDark(box, 0.9, 0.9))
    }

    @Test("The pictures of a page are cut out as they are printed")
    func pictures() async throws {
        let box = PageBox(0, 0, 500, 500), right = PageBox(600, 100, 900, 400)
        let page = try PagePicture(url: file(), kind: .pdf, page: 1)
        let pictures = try await PageRenderer().pictures([box, right], of: page)
        let dark = try #require(pictures[box]), light = try #require(pictures[right])
        #expect(dark.share == 0.5 && abs(Double(dark.height) / Double(dark.width) - 2) < 0.02 && dark.width > 400)
        func shade(_ picture: ExportPicture) throws -> CGFloat {
            let image = try #require(NSBitmapImageRep(data: picture.jpeg))
            return try #require(image.colorAt(x: image.pixelsWide / 2, y: image.pixelsHigh / 2)?.usingColorSpace(.deviceRGB)).brightnessComponent
        }
        #expect(try shade(dark) < 0.1 && shade(light) > 0.9)
    }

    @Test("Other files are refused")
    func refused() async throws {
        let url = URL.temporaryDirectory.appending(path: "\(UUID().uuidString).pdf")
        try Data("hello".utf8).write(to: url)
        await #expect(throws: ImportProblem.type) { _ = try await PageRenderer().inspect(url) }
    }
}
