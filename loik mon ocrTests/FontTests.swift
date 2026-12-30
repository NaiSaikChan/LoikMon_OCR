import CoreText
import MonCore
import PDFKit
import Testing
@testable import loik_mon_ocr

@Suite("Fonts")
struct FontTests {
    @Test("The fonts of the app are there, with all Mon letters", arguments: BundledFont.allCases)
    func bundled(_ font: BundledFont) {
        let face = MonFont(family: font.family).face(size: 18)
        #expect(CTFontCopyFamilyName(face.font) as String == font.family)
        let letters = CTFontCopyCharacterSet(face.font) as CharacterSet
        #expect("ၚၛၜၝၞၟၠကခ္်".unicodeScalars.allSatisfy(letters.contains))
    }

    @Test("Only Padauk has bold letters of its own")
    func bold() {
        #expect(!MonFont(family: "Padauk").face(size: 18, bold: true).isStroked)
        #expect(MonFont(family: "Pyidaungsu").face(size: 18, bold: true).isStroked)
        let helvetica = MonFont(family: "Helvetica").face(size: 18, bold: true, italic: true)
        #expect(!helvetica.isStroked && !helvetica.isSlanted)
    }

    @Test("A font of the Mac without Mon letters is used for the others")
    func installed() throws {
        let font = MonFont(family: "Helvetica")
        #expect(!font.hasMon && font.forExport.family == "Helvetica")
        var book = ExportBook(title: "x", pages: [.init(name: "1", blocks: [TextBlock(text: "လိက်မန် Mon")])])
        book.font = font.forExport
        #expect(try PDFDocument(data: PDFExport.data(book))?.pageCount == 1)
    }

    @MainActor @Test("The list has the fonts of the Mac, without the ones of the app")
    func list() async {
        let fonts = InstalledFonts()
        let watching = Task { await fonts.watch() }
        while fonts.others.isEmpty { try? await Task.sleep(for: .milliseconds(20)) }
        watching.cancel()
        #expect(fonts.others.contains("Helvetica") && !(fonts.withMon + fonts.others).contains("Pyidaungsu"))
    }
}
