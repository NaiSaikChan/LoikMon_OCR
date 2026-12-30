import Foundation
#if canImport(FoundationNetworking)
    import FoundationNetworking
#endif

/// Downloads one large file. When it is interrupted, also by the end of the app, the next try goes on where it stopped.
final class FileDownload: NSObject, URLSessionDataDelegate, @unchecked Sendable {  // the session calls it on one queue
    private let part: URL
    private let progress: @Sendable (Int) -> Void
    private var handle: FileHandle?
    private var written = 0, reported = 0
    private var problem: (any Error)?
    private var done: CheckedContinuation<Void, any Error>?

    private init(part: URL, progress: @escaping @Sendable (Int) -> Void) { (self.part, self.progress) = (part, progress) }

    /// `progress` gets the number of bytes that are on the disk.
    static func load(_ url: URL, to target: URL, size: Int, progress: @escaping @Sendable (Int) -> Void) async throws {
        let part = target.appendingPathExtension("part"), files = FileManager.default
        if !files.fileExists(atPath: part.path) { try Data().write(to: part) }
        var have = (try files.attributesOfItem(atPath: part.path)[.size] as? Int) ?? 0
        if have > size {
            try Data().write(to: part)
            have = 0
        }
        if have < size || size == 0 {
            var request = URLRequest(url: url, cachePolicy: .reloadIgnoringLocalCacheData, timeoutInterval: 60)
            if have > 0 { request.setValue("bytes=\(have)-", forHTTPHeaderField: "Range") }
            let download = FileDownload(part: part, progress: progress)
            let queue = OperationQueue()
            queue.maxConcurrentOperationCount = 1
            let session = URLSession(configuration: .ephemeral, delegate: download, delegateQueue: queue)
            defer { session.invalidateAndCancel() }
            let task = session.dataTask(with: request)
            try await withTaskCancellationHandler {
                try await withCheckedThrowingContinuation { continuation in
                    download.done = continuation
                    task.resume()
                }
            } onCancel: {
                task.cancel()
            }
        }
        if files.fileExists(atPath: target.path) { try files.removeItem(at: target) }
        try files.moveItem(at: part, to: target)
    }

    func urlSession(
        _ session: URLSession, dataTask: URLSessionDataTask, didReceive response: URLResponse,
        completionHandler: @escaping @Sendable (URLSession.ResponseDisposition) -> Void
    ) {
        do {
            let status = (response as? HTTPURLResponse)?.statusCode ?? 0
            guard status == 200 || status == 206 else { throw ModelProblem.server(status) }
            let handle = try FileHandle(forWritingTo: part)
            if status == 200 { try handle.truncate(atOffset: 0) }  // the server sends the file from its start
            written = Int(try handle.seekToEnd())
            self.handle = handle
            completionHandler(.allow)
        } catch {
            problem = error
            completionHandler(.cancel)
        }
    }

    func urlSession(_ session: URLSession, dataTask: URLSessionDataTask, didReceive data: Data) {
        do {
            try handle?.write(contentsOf: data)
            written += data.count
            if written - reported > 2_000_000 {
                reported = written
                progress(written)
            }
        } catch {
            problem = error
            dataTask.cancel()
        }
    }

    func urlSession(_ session: URLSession, task: URLSessionTask, didCompleteWithError error: (any Error)?) {
        try? handle?.close()
        if let error = problem ?? error { done?.resume(throwing: error) } else { done?.resume() }
        done = nil
    }
}
