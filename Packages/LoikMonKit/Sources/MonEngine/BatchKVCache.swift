import Foundation
import MLX
import MLXLMCommon

/// What the attention layers remember about several answers of different length. Shorter ones begin with empty places,
/// which a mask hides.
final class BatchKVCache: BaseKVCache {
    private var keys: MLXArray
    private var values: MLXArray
    private var padding: [Int]
    private let step = 256

    /// - Parameter single: keys and values of each picture, `[1, heads, length, size]`.
    init(_ single: [(keys: MLXArray, values: MLXArray)]) {
        let lengths = single.map { $0.keys.dim(2) }, longest = lengths.max() ?? 0
        let padding = lengths.map { longest - $0 }
        func joined(_ parts: [MLXArray]) -> MLXArray {
            concatenated(zip(parts, padding).map { part, empty in
                empty == 0 ? part : concatenated([MLXArray.zeros([1, part.dim(1), empty, part.dim(3)], dtype: part.dtype), part], axis: 2)
            })
        }
        keys = joined(single.map(\.keys))
        values = joined(single.map(\.values))
        self.padding = padding
        super.init()
        offset = longest
    }

    override func innerState() -> [MLXArray] { [keys, values] }

    override func update(keys new: MLXArray, values newValues: MLXArray) -> (MLXArray, MLXArray) {
        let start = offset, end = start + new.dim(2)
        if end > keys.dim(2) {
            func longer(_ array: MLXArray) -> MLXArray {
                let more = MLXArray.zeros([array.dim(0), array.dim(1), max(step, end - start), array.dim(3)], dtype: array.dtype)
                return concatenated([array[.ellipsis, ..<start, 0...], more], axis: 2)
            }
            (keys, values) = (longer(keys), longer(values))
        }
        offset = end
        keys[.ellipsis, start..<end, 0...] = new
        values[.ellipsis, start..<end, 0...] = newValues
        return (keys[.ellipsis, ..<end, 0...], values[.ellipsis, ..<end, 0...])
    }

    override func makeMask(n: Int, windowSize: Int?, returnArray: Bool) -> MLXFast.ScaledDotProductAttentionMaskMode {
        guard padding.contains(where: { $0 > 0 }) else { return .none }
        let places = MLXArray(0..<offset + n)
        return .array(greaterEqual(places[.newAxis, 0...], MLXArray(padding)[0..., .newAxis])[0..., .newAxis, .newAxis, 0...])
    }

    /// Keeps only these answers.
    func keep(_ rows: [Int]) {
        let index = MLXArray(rows)
        padding = rows.map { padding[$0] }
        keys = keys[index]
        values = values[index]
    }
}
