import Foundation
import WebKit

final class MoveKitMediaStore: @unchecked Sendable {
    static let shared = MoveKitMediaStore()
    static let catalogCDNURL = URL(string: "https://cdn.jsdelivr.net/gh/movekit-dev/exercise-database@main/data/exercises.json")!

    private let fm = FileManager.default
    private let session: URLSession
    private var batchTask: Task<Void, Never>?

    var documentsDir: URL {
        fm.urls(for: .documentDirectory, in: .userDomainMask)[0]
    }
    var cacheDir: URL {
        documentsDir.appendingPathComponent("movekit_cache", isDirectory: true)
    }
    var videosDir: URL {
        documentsDir.appendingPathComponent("movekit_media/videos", isDirectory: true)
    }
    var postersDir: URL {
        documentsDir.appendingPathComponent("movekit_media/posters", isDirectory: true)
    }
    var cachedCatalogURL: URL {
        cacheDir.appendingPathComponent("exercises.json")
    }

    init() {
        let cfg = URLSessionConfiguration.default
        cfg.timeoutIntervalForRequest = 30
        cfg.timeoutIntervalForResource = 120
        cfg.httpMaximumConnectionsPerHost = 6
        self.session = URLSession(configuration: cfg)
        ensureDirectories()
    }

    func ensureDirectories() {
        try? fm.createDirectory(at: cacheDir, withIntermediateDirectories: true)
        try? fm.createDirectory(at: videosDir, withIntermediateDirectories: true)
        try? fm.createDirectory(at: postersDir, withIntermediateDirectories: true)
    }

    func sanitizeSlug(_ slug: String) -> String {
        let allowed = CharacterSet(charactersIn: "abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789-_")
        return slug.unicodeScalars.filter { allowed.contains($0) }.map { String($0) }.joined()
    }

    func videoFileURL(for slug: String) -> URL {
        videosDir.appendingPathComponent("\(sanitizeSlug(slug)).mp4")
    }

    func posterFileURL(for slug: String) -> URL {
        postersDir.appendingPathComponent("\(sanitizeSlug(slug)).webp")
    }

    func hasVideo(_ slug: String) -> Bool {
        let url = videoFileURL(for: slug)
        guard let attrs = try? fm.attributesOfItem(atPath: url.path),
              let size = attrs[.size] as? Int64 else { return false }
        return size > 1024
    }

    func hasPoster(_ slug: String) -> Bool {
        let url = posterFileURL(for: slug)
        guard let attrs = try? fm.attributesOfItem(atPath: url.path),
              let size = attrs[.size] as? Int64 else { return false }
        return size > 256
    }

    func cacheStatus() -> [String: Any] {
        ensureDirectories()
        var videos: [String] = []
        var posters: [String] = []
        var totalBytes: Int64 = 0

        if let vFiles = try? fm.contentsOfDirectory(at: videosDir, includingPropertiesForKeys: [.fileSizeKey]) {
            for f in vFiles where f.pathExtension.lowercased() == "mp4" {
                let sz = (try? f.resourceValues(forKeys: [.fileSizeKey]).fileSize).map { Int64($0) } ?? 0
                if sz > 1024 {
                    videos.append(f.deletingPathExtension().lastPathComponent)
                    totalBytes += sz
                }
            }
        }
        if let pFiles = try? fm.contentsOfDirectory(at: postersDir, includingPropertiesForKeys: [.fileSizeKey]) {
            for f in pFiles where f.pathExtension.lowercased() == "webp" {
                let sz = (try? f.resourceValues(forKeys: [.fileSizeKey]).fileSize).map { Int64($0) } ?? 0
                if sz > 256 {
                    posters.append(f.deletingPathExtension().lastPathComponent)
                    totalBytes += sz
                }
            }
        }
        return [
            "videos": videos,
            "posters": posters,
            "totalBytes": totalBytes
        ]
    }

    func clearMediaCache() {
        cancelBatch()
        try? fm.removeItem(at: videosDir)
        try? fm.removeItem(at: postersDir)
        ensureDirectories()
    }

    func syncCatalog() async throws -> Int {
        ensureDirectories()
        let (data, response) = try await session.data(from: Self.catalogCDNURL)
        if let http = response as? HTTPURLResponse, !(200...299).contains(http.statusCode) {
            throw URLError(.badServerResponse)
        }
        guard let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              let list = json["exercises"] as? [Any], !list.isEmpty else {
            throw URLError(.cannotParseResponse)
        }
        try data.write(to: cachedCatalogURL, options: .atomic)
        return list.count
    }

    func downloadFile(from urlString: String, to destURL: URL) async -> Bool {
        guard let url = URL(string: urlString) else { return false }
        if let attrs = try? fm.attributesOfItem(atPath: destURL.path),
           let size = attrs[.size] as? Int64, size > 1024 {
            return true
        }
        do {
            let (tmpURL, response) = try await session.download(from: url)
            if let http = response as? HTTPURLResponse, !(200...299).contains(http.statusCode) {
                try? fm.removeItem(at: tmpURL)
                return false
            }
            if fm.fileExists(atPath: destURL.path) {
                try? fm.removeItem(at: destURL)
            }
            try fm.moveItem(at: tmpURL, to: destURL)
            return true
        } catch {
            return false
        }
    }

    func cacheSingleExercise(slug: String, previewURL: String?, posterURL: String?, includeVideo: Bool) async -> (Bool, Bool) {
        ensureDirectories()
        let safe = sanitizeSlug(slug)
        var gotPoster = hasPoster(safe)
        var gotVideo = hasVideo(safe)

        if !gotPoster, let p = posterURL, !p.isEmpty {
            gotPoster = await downloadFile(from: p, to: posterFileURL(for: safe))
        }
        if includeVideo, !gotVideo, let v = previewURL, !v.isEmpty {
            gotVideo = await downloadFile(from: v, to: videoFileURL(for: safe))
        }
        return (gotVideo, gotPoster)
    }

    func cancelBatch() {
        batchTask?.cancel()
        batchTask = nil
    }

    func startBatchDownload(
        items: [[String: String]],
        includeVideos: Bool,
        onProgress: @escaping (_ completed: Int, _ total: Int, _ failed: Int, _ totalBytes: Int64, _ done: Bool, _ cancelled: Bool) -> Void
    ) {
        cancelBatch()
        ensureDirectories()
        let total = items.count
        if total == 0 {
            let status = cacheStatus()
            let bytes = status["totalBytes"] as? Int64 ?? 0
            onProgress(0, 0, 0, bytes, true, false)
            return
        }

        batchTask = Task {
            var completed = 0
            var failed = 0
            let maxConcurrent = 4
            var nextIndex = 0

            await withTaskGroup(of: Bool.self) { group in
                let initialBatch = min(maxConcurrent, total)
                for _ in 0..<initialBatch {
                    let item = items[nextIndex]
                    nextIndex += 1
                    group.addTask {
                        if Task.isCancelled { return false }
                        let slug = item["slug"] ?? ""
                        if slug.isEmpty { return false }
                        let (gotV, gotP) = await self.cacheSingleExercise(
                            slug: slug,
                            previewURL: item["preview"],
                            posterURL: item["poster"],
                            includeVideo: includeVideos
                        )
                        return includeVideos ? gotV : gotP
                    }
                }

                for await ok in group {
                    completed += 1
                    if !ok { failed += 1 }
                    if completed % 3 == 0 || completed == total || Task.isCancelled {
                        let bytes = (self.cacheStatus()["totalBytes"] as? Int64) ?? 0
                        onProgress(completed, total, failed, bytes, false, Task.isCancelled)
                    }
                    if !Task.isCancelled && nextIndex < total {
                        let item = items[nextIndex]
                        nextIndex += 1
                        group.addTask {
                            if Task.isCancelled { return false }
                            let slug = item["slug"] ?? ""
                            if slug.isEmpty { return false }
                            let (gotV, gotP) = await self.cacheSingleExercise(
                                slug: slug,
                                previewURL: item["preview"],
                                posterURL: item["poster"],
                                includeVideo: includeVideos
                            )
                            return includeVideos ? gotV : gotP
                        }
                    }
                }
            }

            let cancelled = Task.isCancelled
            let bytes = (self.cacheStatus()["totalBytes"] as? Int64) ?? 0
            onProgress(completed, total, failed, bytes, true, cancelled)
        }
    }
}

final class MoveKitSchemeHandler: NSObject, WKURLSchemeHandler {
    private let lock = NSLock()
    private var activeTasks = Set<ObjectIdentifier>()

    private func markActive(_ task: WKURLSchemeTask) {
        lock.lock()
        activeTasks.insert(ObjectIdentifier(task))
        lock.unlock()
    }

    private func isActive(_ task: WKURLSchemeTask) -> Bool {
        lock.lock()
        let ok = activeTasks.contains(ObjectIdentifier(task))
        lock.unlock()
        return ok
    }

    private func removeActive(_ task: WKURLSchemeTask) {
        lock.lock()
        activeTasks.remove(ObjectIdentifier(task))
        lock.unlock()
    }

    func webView(_ webView: WKWebView, stop urlSchemeTask: WKURLSchemeTask) {
        removeActive(urlSchemeTask)
    }

    func webView(_ webView: WKWebView, start urlSchemeTask: WKURLSchemeTask) {
        markActive(urlSchemeTask)
        guard let url = urlSchemeTask.request.url else {
            finishWithError(urlSchemeTask, code: 400)
            return
        }

        let path = url.path.trimmingCharacters(in: CharacterSet(charactersIn: "/"))
        let rangeHeader = urlSchemeTask.request.value(forHTTPHeaderField: "Range")

        DispatchQueue.global(qos: .userInitiated).async {
            guard self.isActive(urlSchemeTask) else { return }

            if path.isEmpty || path == "index.html" {
                self.serveBundleFile("index.html", mime: "text/html; charset=utf-8", url: url, rangeHeader: nil, task: urlSchemeTask)
                return
            }

            if path == "movekit-exercises.json" {
                let cached = MoveKitMediaStore.shared.cachedCatalogURL
                if FileManager.default.fileExists(atPath: cached.path) {
                    self.serveDiskFile(cached, mime: "application/json; charset=utf-8", url: url, rangeHeader: nil, task: urlSchemeTask)
                } else {
                    self.serveBundleFile("movekit-exercises.json", mime: "application/json; charset=utf-8", url: url, rangeHeader: nil, task: urlSchemeTask)
                }
                return
            }

            if path.hasPrefix("media/videos/") {
                let slug = URL(fileURLWithPath: path).deletingPathExtension().lastPathComponent
                let fileURL = MoveKitMediaStore.shared.videoFileURL(for: slug)
                self.serveDiskFile(fileURL, mime: "video/mp4", url: url, rangeHeader: rangeHeader, task: urlSchemeTask)
                return
            }

            if path.hasPrefix("media/posters/") {
                let slug = URL(fileURLWithPath: path).deletingPathExtension().lastPathComponent
                let fileURL = MoveKitMediaStore.shared.posterFileURL(for: slug)
                self.serveDiskFile(fileURL, mime: "image/webp", url: url, rangeHeader: nil, task: urlSchemeTask)
                return
            }

            let mime = self.mimeType(for: path)
            self.serveBundleFile(path, mime: mime, url: url, rangeHeader: rangeHeader, task: urlSchemeTask)
        }
    }

    private func mimeType(for path: String) -> String {
        switch URL(fileURLWithPath: path).pathExtension.lowercased() {
        case "html": return "text/html; charset=utf-8"
        case "js": return "application/javascript; charset=utf-8"
        case "css": return "text/css; charset=utf-8"
        case "json": return "application/json; charset=utf-8"
        case "jpg", "jpeg": return "image/jpeg"
        case "png": return "image/png"
        case "webp": return "image/webp"
        case "mp4": return "video/mp4"
        case "svg": return "image/svg+xml"
        default: return "application/octet-stream"
        }
    }

    private func serveBundleFile(_ filename: String, mime: String, url: URL, rangeHeader: String?, task: WKURLSchemeTask) {
        let webFolder = Bundle.main.url(forResource: "Web", withExtension: nil)
        let candidate = webFolder?.appendingPathComponent(filename)
        if let fileURL = candidate, FileManager.default.fileExists(atPath: fileURL.path) {
            serveDiskFile(fileURL, mime: mime, url: url, rangeHeader: rangeHeader, task: task)
            return
        }
        let name = URL(fileURLWithPath: filename).deletingPathExtension().lastPathComponent
        let ext = URL(fileURLWithPath: filename).pathExtension
        if let direct = Bundle.main.url(forResource: name, withExtension: ext) {
            serveDiskFile(direct, mime: mime, url: url, rangeHeader: rangeHeader, task: task)
            return
        }
        finishWithError(task, code: 404)
    }

    private func serveDiskFile(_ fileURL: URL, mime: String, url: URL, rangeHeader: String?, task: WKURLSchemeTask) {
        guard FileManager.default.fileExists(atPath: fileURL.path),
              let attrs = try? FileManager.default.attributesOfItem(atPath: fileURL.path),
              let totalSize = attrs[.size] as? Int64, totalSize > 0 else {
            finishWithError(task, code: 404)
            return
        }

        var statusCode = 200
        var startOffset: Int64 = 0
        var endOffset: Int64 = totalSize - 1

        if let range = rangeHeader, range.lowercased().hasPrefix("bytes=") {
            let spec = range.dropFirst(6).split(separator: ",").first.map(String.init) ?? ""
            let parts = spec.split(separator: "-", omittingEmptySubsequences: false)
            if parts.count == 2 {
                if let s = Int64(parts[0]) {
                    startOffset = max(0, min(s, totalSize - 1))
                    if let e = Int64(parts[1]) {
                        endOffset = max(startOffset, min(e, totalSize - 1))
                    } else {
                        endOffset = totalSize - 1
                    }
                    statusCode = 206
                } else if let suffix = Int64(parts[1]), suffix > 0 {
                    startOffset = max(0, totalSize - suffix)
                    endOffset = totalSize - 1
                    statusCode = 206
                }
            }
        }

        let length = endOffset - startOffset + 1
        var headers: [String: String] = [
            "Content-Type": mime,
            "Accept-Ranges": "bytes",
            "Content-Length": "\(length)",
            "Cache-Control": "no-cache"
        ]
        if statusCode == 206 {
            headers["Content-Range"] = "bytes \(startOffset)-\(endOffset)/\(totalSize)"
        }

        guard let handle = try? FileHandle(forReadingFrom: fileURL) else {
            finishWithError(task, code: 500)
            return
        }
        defer { try? handle.close() }

        do {
            try handle.seek(toOffset: UInt64(startOffset))
            guard let response = HTTPURLResponse(url: url, statusCode: statusCode, httpVersion: "HTTP/1.1", headerFields: headers) else {
                finishWithError(task, code: 500)
                return
            }

            DispatchQueue.main.sync {
                guard self.isActive(task) else { return }
                task.didReceive(response)
            }

            var remaining = length
            let chunkSize = 256 * 1024
            while remaining > 0 {
                guard isActive(task) else { return }
                let toRead = Int(min(Int64(chunkSize), remaining))
                guard let chunk = try handle.read(upToCount: toRead), !chunk.isEmpty else { break }
                remaining -= Int64(chunk.count)
                DispatchQueue.main.sync {
                    guard self.isActive(task) else { return }
                    task.didReceive(chunk)
                }
            }

            DispatchQueue.main.sync {
                guard self.isActive(task) else { return }
                task.didFinish()
                self.removeActive(task)
            }
        } catch {
            finishWithError(task, code: 500)
        }
    }

    private func finishWithError(_ task: WKURLSchemeTask, code: Int) {
        DispatchQueue.main.async {
            guard self.isActive(task) else { return }
            let err = NSError(domain: "MoveKitSchemeHandler", code: code, userInfo: nil)
            task.didFailWithError(err)
            self.removeActive(task)
        }
    }
}
