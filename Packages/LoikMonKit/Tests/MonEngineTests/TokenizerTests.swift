import Foundation
import Testing
@testable import MonEngine

@Suite("Tokenizer")
struct TokenizerTests {
    @Test("Marks that are not normalized go first; what is left is cut into characters")
    func order() throws {
        let json = """
            {"added_tokens": [
              {"id": 10, "content": " this", "normalized": false}, {"id": 11, "content": "R ", "normalized": true},
              {"id": 12, "content": "OC", "normalized": true}, {"id": 13, "content": "<b>", "normalized": false}],
             "model": {"vocab": {"<unk>": 0, "R": 1, "x": 2, "\\u1000": 3}, "unk_token": "<unk>"}}
            """
        let url = FileManager.default.temporaryDirectory.appending(path: "tokenizer-\(UUID().uuidString).json")
        defer { try? FileManager.default.removeItem(at: url) }
        try Data(json.utf8).write(to: url)
        let tokenizer = try CharacterTokenizer(contentsOf: url)
        #expect(tokenizer.encode("OCR this<b>\u{1000}xq") == [12, 1, 10, 13, 3, 2, 0])
        #expect(tokenizer.decode([12, 1, 10, 13, 3]) == "OCR this<b>\u{1000}")
    }

    @Test("Answers that repeat themselves are stopped")
    func loops() {
        #expect(LoopCheck.repeats((0..<600).map { $0 % 7 }))
        #expect(!LoopCheck.repeats((0..<600).map { $0 * $0 % 1009 }))
    }

    @Test("The model sees pictures in steps of 32 pixels")
    func sizes() {
        #expect(PictureInput.size(width: 1000, height: 1415) == (992, 1408))
        let small = PictureInput.size(width: 40, height: 40)
        #expect(small.width * small.height >= 65_536 && small.width % 32 == 0)
    }
}
