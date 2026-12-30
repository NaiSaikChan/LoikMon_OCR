import Foundation
import Testing

@testable import MonCore

@Suite("Pages")
struct PageTests {
    struct Picture: Decodable {
        let width: Int, height: Int, pixels: [UInt8]
        var image: RGBImage { RGBImage(width: width, height: height, pixels: pixels) }
    }

    @Test("Paragraphs find the same boxes as in the Python version")
    func layouts() throws {
        struct Case: Decodable { let raw: String, lengths: [Int], sizes: [Int], match: [[Int]], found: Int }
        for one in try Fixture.load("layouts", as: [Case].self) {
            let blocks = PageLayout.blocks(from: one.raw)
            #expect(blocks.count == one.found)
            guard blocks.count == one.sizes.count else { continue }
            #expect(PageLayout.sizes(blocks, total: one.lengths.reduce(0, +)) == one.sizes)
            #expect(PageLayout.match(lengths: one.lengths, counts: one.sizes) == one.match)
        }
    }

    @Test("Pictures are resized and turned bit for bit like in Pillow")
    func resized() throws {
        struct Size: Decodable { let method: String, to: Picture }
        struct Turn: Decodable {
            let degrees: Int, picture: Picture
            init(from decoder: any Decoder) throws {
                var values = try decoder.unkeyedContainer()
                (degrees, picture) = (try values.decode(Int.self), try values.decode(Picture.self))
            }
        }
        struct Case: Decodable { let image: Picture, sizes: [Size], turned: [Turn] }
        let one = try Fixture.load("resized", as: Case.self)
        for size in one.sizes {
            let method = size.method == "lanczos" ? Resampler.lanczos : .bicubic
            #expect(method.resized(one.image.image, width: size.to.width, height: size.to.height) == size.to.image)
        }
        for turn in one.turned { #expect(one.image.image.turned(turn.degrees) == turn.picture.image) }
    }

    @Test("Headers and footers of a whole book", .enabled(if: Fixture.large != nil))
    func margins() throws {
        let folder = try #require(Fixture.large)
        let expected: [String: [Double]] = try Fixture.load("book")
        var pages: [Int: InkMap] = [:]
        for name in expected.keys {
            let number = try #require(Int(name))
            let data = try Data(contentsOf: folder.appending(path: "book\(number < 10 ? "0" : "")\(number).gray"))
            pages[number] = InkMap(GrayImage(width: 700, height: 1000, pixels: [UInt8](data)))
        }
        let bodies = Margins.bodies(of: pages.keys.sorted(), in: pages)
        for (name, body) in expected {
            let mine = try #require(bodies[Int(name)!])
            #expect(abs(mine.top - body[0]) < 1e-9 && abs(mine.bottom - body[1]) < 1e-9, "page \(name): \(mine) instead of \(body)")
        }
    }

    @Test("Cleaning, cutting and resizing whole pages", .enabled(if: Fixture.large != nil))
    func wholePages() throws {
        struct Case: Decodable { let width: Int, height: Int, clean: Int, halves: [[Int]], to: [Int], resized: Int }
        for (name, one) in try Fixture.load("pages", as: [String: Case].self) {
            let data = try Data(contentsOf: Fixture.large!.appending(path: "\(name).rgb"))
            let image = RGBImage(width: one.width, height: one.height, pixels: [UInt8](data))
            #expect(PageCleaner.withoutShowThrough(image).pixels.reduce(0) { $0 + Int($1) } == one.clean, "\(name)")
            #expect(PageCleaner.halves(image).map { [$0.width, $0.height] } == one.halves, "\(name)")
            let resized = Resampler.bicubic.resized(image, width: one.to[0], height: one.to[1])
            #expect(resized.pixels.indices.reduce(0) { $0 + Int(resized.pixels[$1]) * ($1 % 251) } == one.resized, "\(name)")
        }
    }

    @Test func numberAtTheFootOfEachPage() {
        func page(_ seed: Int, _ number: Bool) -> InkMap {
            var pixels = [UInt8](repeating: 255, count: 700 * 1000)
            func bar(_ x: Range<Int>, _ y: Range<Int>) { for y in y { for x in x { pixels[y * 700 + x] = 0 } } }
            for y in stride(from: 100, to: 900, by: 40) {  // lines that differ from page to page
                for word in 0..<12 where (word * 7 + y / 40 * seed + seed * word * word) % 5 > 1 { bar(60 + word * 48..<100 + word * 48, y..<y + 14) }
            }
            if number { bar(340..<360, 950..<964) }
            return InkMap(GrayImage(width: 700, height: 1000, pixels: pixels))
        }
        let bodies = Margins.bodies(of: [1, 2, 3], in: [1: page(1, true), 2: page(2, true), 3: page(3, true)])
        #expect(bodies[2]?.top == 0)
        #expect(abs((bodies[2]?.bottom ?? 1) - 0.935) < 0.02)
        #expect(Margins.bodies(of: [1], in: [1: page(1, false), 2: page(2, false), 3: page(3, false)])[1] == .whole)
    }
}
