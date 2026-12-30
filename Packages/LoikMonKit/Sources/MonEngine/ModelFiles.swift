import Foundation
import MLX
import MLXNN
import MLXVLM
import MonCore

/// A model on this Mac: a folder with `config.json`, `tokenizer.json` and `model.safetensors`.
public enum ModelFiles {
    static let bits = 8, groupSize = 64
    static let names = ["config.json", "tokenizer.json", "model.safetensors"]
    static let weights = "model.safetensors"

    private struct Kind: Decodable { let model_type: String }

    /// Whether this version of the app can use a model, by its `config.json`.
    public static func check(config url: URL) throws {
        let kind = try JSONDecoder().decode(Kind.self, from: Data(contentsOf: url)).model_type
        guard kind == "qwen3_5" else { throw ReaderError.unknownModel(kind) }
    }

    private static func empty(_ folder: URL) throws -> Qwen35 {
        let config = folder.appending(path: "config.json")
        try check(config: config)
        return Qwen35(try JSONDecoder().decode(Qwen35Configuration.self, from: Data(contentsOf: config)))
    }

    /// The part that looks at the picture stays as it is: it takes little time, and rounding it costs accuracy.
    private static func shrink(_ model: Qwen35) {
        quantize(model: model, groupSize: groupSize, bits: bits) { path, _ in !path.contains("vision") }
    }

    /// Makes the published model ready for this Mac: the language part gets 8 bits for each weight, which halves the
    /// memory and is faster. Done once after a download.
    public static func convert(from source: URL, to target: URL) throws {
        try withError {
            let files = FileManager.default
            try files.createDirectory(at: target, withIntermediateDirectories: true)
            let model = try empty(source)
            let (raw, metadata) = try loadArraysAndMetadata(url: source.appending(path: weights))
            try model.update(parameters: .unflattened(try model.sanitize(weights: raw, metadata: metadata)), verify: .all)
            shrink(model)
            let parameters = Dictionary(uniqueKeysWithValues: model.parameters().flattened())
            try save(arrays: parameters, metadata: ["format": "mlx"], url: target.appending(path: weights))
            for name in names where name != weights {
                let copy = target.appending(path: name)
                if files.fileExists(atPath: copy.path(percentEncoded: false)) { try files.removeItem(at: copy) }
                try files.copyItem(at: source.appending(path: name), to: copy)
            }
        }
        Memory.clearCache()
    }

    static func load(from folder: URL) throws -> Qwen35 {
        let model = try empty(folder)
        shrink(model)
        try model.update(parameters: .unflattened(loadArrays(url: folder.appending(path: weights))), verify: .all)
        model.train(false)
        try model.prepare()
        eval(model)
        return model
    }
}
