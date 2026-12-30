import Foundation
#if canImport(FoundationNetworking)
    import FoundationNetworking
#endif

/// The place on Hugging Face where new models are published.
public struct ModelCatalog: Sendable {
    public static let published = ModelCatalog(site: URL(string: "https://huggingface.co")!, repository: "saikchan/surya-mon-ocr")

    public let site: URL
    public let repository: String

    public init(site: URL, repository: String) { (self.site, self.repository) = (site, repository) }

    private struct About: Decodable {
        struct File: Decodable {
            struct Large: Decodable { let sha256: String }
            let rfilename: String, size: Int?, lfs: Large?
        }
        let sha: String, siblings: [File]
    }
    private struct References: Decodable {
        struct Tag: Decodable { let name: String }
        let tags: [Tag]
    }

    /// The newest model.
    public func newest() async throws -> PublishedModel {
        let base = site.appending(path: "api/models/\(repository)")
        let about: About = try await get(base.appending(queryItems: [URLQueryItem(name: "blobs", value: "true")]))
        let references: References? = try? await get(base.appending(path: "refs"))
        let files = PublishedModel.fileNames.compactMap { name in about.siblings.first { $0.rfilename == name } }
        guard files.count == PublishedModel.fileNames.count else { throw ModelProblem.notComplete }
        return PublishedModel(
            name: Self.newestTag(references?.tags.map(\.name) ?? []) ?? String(about.sha.prefix(7)), commit: about.sha,
            files: files.map { PublishedModel.File(name: $0.rfilename, size: $0.size ?? 0, sha256: $0.lfs?.sha256) })
    }

    /// Of "v2", "v10" and "old", it is "v10".
    static func newestTag(_ tags: [String]) -> String? {
        tags.compactMap { tag in tag.hasPrefix("v") ? Int(tag.dropFirst()).map { (tag, $0) } : nil }.max { $0.1 < $1.1 }?.0
    }

    func address(of file: String, in model: PublishedModel) -> URL { site.appending(path: "\(repository)/resolve/\(model.commit)/\(file)") }

    private func get<T: Decodable>(_ url: URL) async throws -> T {
        let request = URLRequest(url: url, cachePolicy: .reloadIgnoringLocalCacheData, timeoutInterval: 20)
        let (data, response) = try await URLSession.shared.data(for: request)
        guard (response as? HTTPURLResponse)?.statusCode == 200 else { throw ModelProblem.server((response as? HTTPURLResponse)?.statusCode ?? 0) }
        return try JSONDecoder().decode(T.self, from: data)
    }
}
