import Foundation
import Testing

@testable import MonCore

@Suite("Spelling rules")
struct TextTests {
    @Test("Every line gets the spelling that the Python version gives it")
    func normalize() throws {
        let cases: [[String]] = try Fixture.load("normalize")
        let wrong = cases.filter { !same(SpellingRules.normalize($0[0]), $0[1]) }
        #expect(cases.count > 100)
        #expect(wrong.isEmpty, "\(wrong.count) of \(cases.count), such as \(wrong.first.map { [$0[0], $0[1], SpellingRules.normalize($0[0])] } ?? [])")
    }

    @Test(arguments: [
        ("ပ၀ါ", "ပဝါ"), ("၂ဝ၁၂", "၂၀၁၂"), ("(၆ဝ)", "(၆၀)"), ("ဇျာ", "ၛာ"), ("မၚ်းသည်", "မင်းသည်"),
        ("သၟာဆတ္တာ(သၟာခေပ်သော်)ဂှ်", "သၟာဆတ္တာ (သၟာခေပ်သော်) ဂှ်"), ("ဗီုရုပ်PHOTOဒးဒးရးရးမွဲဗီု", "ဗီုရုပ် PHOTO ဒးဒးရးရးမွဲဗီု"),
        ("စှ\u{103a}\u{1031}\u{102c}", "စှ\u{1031}\u{102c}\u{103a}"), ("ပ\u{1031}\u{103e}\u{102c}\u{103a}", "ပ\u{103e}\u{1031}\u{102c}\u{103a}"),
        ("စှ\u{1031}\u{103a}\u{102c}", "စှ\u{1031}\u{102c}\u{103a}"), ("ရ\u{103e}\u{103a}\u{1031} သ\u{103e}\u{103a}\u{1031}", "ရ\u{103e}\u{103a}\u{1031} သ\u{103e}\u{103a}\u{1031}"),
        ("တ\u{103e}\u{1031}\u{103a}", "တ\u{103e}\u{103a}\u{1031}"), ("ဗ\u{103e}\u{1031}\u{103a}", "ဗ\u{103e}\u{103a}\u{1031}"), ("ပ\u{1031}\u{103e}\u{103a}", "ပ\u{103e}\u{103a}\u{1031}"),
        ("စ\u{103a}\u{103e}\u{1031}\u{102c}", "စှော်"), ("ယောက်ျား ဂှ် ကေၚ်", "ယောက်ျား ဂှ် ကေၚ်"),
        ("ဍုၚ်မန်", "ဍုၚ်မန်"), ("(မန်)။", "(မန်)။"),
    ])
    func rules(read: String, right: String) {
        #expect(same(SpellingRules.normalize(read), right))
    }

    @Test func syllables() throws {
        struct Case: Decodable {
            let text: String, parts: [String]
            init(from decoder: any Decoder) throws {
                var values = try decoder.unkeyedContainer()
                (text, parts) = (try values.decode(String.self), try values.decode([String].self))
            }
        }
        for one in try Fixture.load("syllables", as: [Case].self) {
            let parts = Syllables.split(one.text)
            #expect(parts.count == one.parts.count && zip(parts, one.parts).allSatisfy(same), "\(one.text)")
        }
    }

    @Test("HTML of the model becomes the same text")
    func answers() throws {
        for one in try Fixture.load("answers", as: [[String]].self) {
            let text = ModelAnswer.text(from: one[0])
            #expect(same(text, one[1]), "\(one[0])\n--- \(text)\n--- \(one[1])")
        }
    }

    @Test func boldAndItalic() throws {
        struct Piece: Decodable {
            let piece: StyledPiece
            init(from decoder: any Decoder) throws {
                var values = try decoder.unkeyedContainer()
                piece = StyledPiece(bold: try values.decode(Bool.self), italic: try values.decode(Bool.self), text: try values.decode(String.self))
            }
        }
        struct Case: Decodable { let letters: [Piece], marked: String, pieces: [Piece], what: String, replaced: String }
        for one in try Fixture.load("styled", as: [Case].self) {
            #expect(same(StyledPiece.markup(one.letters.map(\.piece)), one.marked), "\(one.marked)")
            #expect(StyledPiece.pieces(of: one.marked) == one.pieces.map(\.piece))
            #expect(same(StyledPiece.replacing(one.what, with: "ၜဳ", in: one.marked), one.replaced), "\(one.marked) \(one.what)")
        }
    }

    @Test func cutKeepsTheLook() {
        #expect(StyledPiece.cut("a <b>bcd</b> e", from: 3, to: 6) == "<b>cd</b> ")
        #expect(StyledPiece.cut("a <b>bcd</b> e", from: 5) == " e")
    }

    @Test func tables() {
        let rows = [["က", "ခ <b>"], ["", "a & b"]]
        #expect(TextTable.rows(of: TextTable.text(of: rows)) == rows)
        #expect(TextTable.rows(of: "| က | ခ |\nဂ") == nil)
        #expect(TextTable.rows(of: "| က |\n| ခ | ဂ |") == [["က", ""], ["ခ", "ဂ"]])
    }

    @Test func pageRanges() {
        #expect(PageRange.pages(in: "၁-၃၊ 5", of: 9) == [1, 2, 3, 5])
        #expect(PageRange.pages(in: "", of: 2) == [1, 2])
        #expect(PageRange.pages(in: "3-1", of: 9) == nil)
        #expect(PageRange.pages(in: "8-10", of: 9) == nil)
        #expect(PageRange.text(for: [5, 1, 2, 3, 9]) == "1-3, 5, 9")
    }

    @Test("Lines end only between syllables")
    func lineBreaks() {
        let text = "လိက်မပလေဝ်ဂွံ ကၞပ်။ က္ဍိုပ် abc", whole = text as NSString
        let breaks = (1..<whole.length).filter { Syllables.allowsBreak(before: $0, in: whole) }
        var ends: Set<Int> = [], at = 0
        for syllable in Syllables.split(text) { at += syllable.utf16.count; ends.insert(at) }
        // Beside the ends of syllables only around spaces, section marks and in English.
        for place in breaks where !ends.contains(place) { #expect(" ။abc".utf16.contains(whole.character(at: place)) || whole.character(at: place - 1) == 0x20) }
        #expect(ends.subtracting([whole.length]).isSubset(of: breaks))
        #expect(Syllables.keptTogether("ပလေဝ်ဂွံ က္ဍိုပ် ab") == "ပလေ\u{2060}ဝ်ဂွံ က္ဍို\u{2060}ပ် ab")
    }
}
