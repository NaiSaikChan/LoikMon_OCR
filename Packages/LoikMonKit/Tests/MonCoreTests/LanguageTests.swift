import Foundation
import Testing
@testable import MonCore

@Suite("Words on the screen")
struct LanguageTests {
    @Test("Every word has an English and a Burmese text, and no text is left over")
    func complete() {
        let keys = Set(Words.table.keys.filter { !$0.contains(".") })
        #expect(keys == Set(Word.allCases.map(\.rawValue)))
        for (key, texts) in Words.table where !key.contains(".") { #expect(texts["en"] != nil && texts["my"] != nil, "\(key)") }
    }

    @Test("The same places for numbers in every language")
    func places() {
        for (key, texts) in Words.table where !key.contains(".") {
            let places = texts.mapValues { text in Set((0..<3).filter { text.contains("{\($0)}") }) }
            #expect(Set(places.values).count == 1, "\(key)")
        }
    }

    @Test("Numbers, plurals and missing Mon words")
    func forms() {
        #expect(Words(.english)[.pages, 1] == "1 page" && Words(.english)[.pages, 12] == "12 pages")
        #expect(Words(.burmese)[.pages, 12].contains("၁၂") && Words(.mon).digits(2015) == "၂၀၁၅")
        #expect(Words(.mon)[.settings] == Words(.burmese)[.settings] && Words(.mon)[.start] != Words(.burmese)[.start])
        #expect(Words(.english).duration(7300) == "2 h 2 min" && Words(.english).duration(60) == "1 minute")
        #expect(AppLanguage.preferred(by: ["fr-FR", "my-MM", "en"]) == .burmese && AppLanguage.preferred(by: []) == .english)
    }
}
