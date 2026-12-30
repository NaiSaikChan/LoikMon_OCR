import Foundation
import MLX
import MLXLMCommon
import MLXVLM
import MonCore

/// The opened model. It belongs to one `MLXPageReader`, which lets only one task use it at a time.
final class MonModel {
    private static let end = 2, picturePlace = 11
    private static let positionShift = LMOutput.Key<MLXArray>("qwen35.ropeDeltas")

    private let net: Qwen35
    private let tokenizer: CharacterTokenizer

    init(folder: URL) throws {
        net = try ModelFiles.load(from: folder)
        tokenizer = try CharacterTokenizer(contentsOf: folder.appending(path: "tokenizer.json"))
    }

    /// What the model remembers after it has looked at a picture and read the question.
    private struct Look {
        var token: MLXArray
        var cache: [any KVCache]
        /// How far the positions of the text are from their count, because a picture takes fewer positions than tokens.
        var shift: MLXArray
    }

    private func look(at picture: RGBImage, _ question: ModelQuestion) throws -> Look {
        let (pixels, frame) = PictureInput.patches(of: picture)
        let places = frame.product / (PictureInput.merge * PictureInput.merge)
        let tokens =
            tokenizer.encode("<|im_start|>user\n<|vision_start|>") + Array(repeating: Self.picturePlace, count: places)
            + tokenizer.encode("<|vision_end|>\(question.prompt)<|im_end|>\n<|im_start|>assistant\n")
        let input = LMInput(
            text: .init(tokens: MLXArray(tokens.map(Int32.init))[.newAxis, 0...]), image: .init(pixels: pixels, frames: [frame]))
        let cache = try net.newCache(parameters: nil)
        guard case .logits(let output) = try net.prepare(input, cache: cache, state: nil, prefill: PrefillParameters(stepSize: 2048)),
            let shift = output.state?[Self.positionShift]
        else { throw ReaderError.unknownModel("qwen3_5") }
        let token = argMax(output.logits[0..., -1, 0...], axis: -1)
        eval([token, shift] + cache.flatMap(\.state))
        return Look(token: token, cache: cache, shift: shift.reshaped(1))
    }

    /// Puts the memories of several pictures together, so that all answers are written at once.
    private static func joined(_ looks: [Look]) throws -> Look {
        guard looks.count > 1 else { return looks[0] }
        var cache: [any KVCache] = [], padding: [Int]?
        for layer in looks[0].cache.indices {
            let layers = looks.map { $0.cache[layer] }
            if let all = layers as? [MambaCache] {
                let one = MambaCache()
                for slot in 0..<2 { one[slot] = concatenated(all.compactMap { $0[slot] }) }
                one.offset = all.map(\.offset).max() ?? 0
                cache.append(one)
            } else {
                let parts = layers.compactMap { $0.currentKeyValues() }
                guard parts.count == looks.count else { throw ReaderError.unknownModel("qwen3_5") }
                let lengths = parts.map { $0.keys.dim(2) }, longest = lengths.max() ?? 0
                padding = lengths.map { longest - $0 }
                cache.append(BatchKVCache(parts))
            }
        }
        // The layers count from the longest answer, so the empty places in front of a shorter one are taken off again.
        let empty = MLXArray((padding ?? looks.map { _ in 0 }).map(Int32.init))
        return Look(token: concatenated(looks.map(\.token)), cache: cache, shift: concatenated(looks.map(\.shift)).asType(.int32) - empty)
    }

    /// Always the most likely next letter, for all pictures at once. An answer that has ended leaves the group, so the
    /// others get faster.
    func read(_ pictures: [RGBImage], _ question: ModelQuestion) throws -> [ModelReply] {
        var now = try Self.joined(pictures.map { try look(at: $0, question) })
        Memory.clearCache()
        var answers = [[Int]](repeating: [], count: pictures.count)
        var endings = [ModelReply.Ending](repeating: .tooLong, count: pictures.count)
        var rows = Array(pictures.indices)  // which picture each row belongs to
        for step in 1...question.limit {
            // The next letter is started before this one is looked at, so that the GPU never waits.
            var state = LMOutput.State()
            state[Self.positionShift] = now.shift
            let output = net(.init(tokens: now.token[0..., .newAxis]), cache: now.cache, state: state)
            var next = argMax(output.logits[0..., -1, 0...], axis: -1)
            asyncEval(next)
            var keep: [Int] = []
            for (row, token) in now.token.asArray(Int.self).enumerated() {
                let picture = rows[row]
                if token == Self.end {
                    endings[picture] = .complete
                    continue
                }
                answers[picture].append(token)
                if LoopCheck.isDue(step), LoopCheck.repeats(answers[picture]) {
                    endings[picture] = .repeats
                    continue
                }
                keep.append(row)
            }
            if keep.isEmpty { break }
            if keep.count < rows.count {
                rows = keep.map { rows[$0] }
                let index = MLXArray(keep)
                next = next[index]
                now.shift = now.shift[index]
                for layer in now.cache {
                    (layer as? ArraysCache)?.filter(batchIndices: index)
                    (layer as? BatchKVCache)?.keep(keep)
                }
            }
            now.token = next
        }
        return zip(answers, endings).map { ModelReply(text: tokenizer.decode($0), tokens: $0.count, ending: $1) }
    }
}
