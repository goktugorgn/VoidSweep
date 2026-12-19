import CryptoKit
import Darwin
import Foundation

public struct ExactDuplicateScanner: Sendable {
    private let cacheDirectory: URL?

    public init(cacheDirectory: URL? = nil) {
        self.cacheDirectory = cacheDirectory
    }

    public func scan(
        roots: [URL],
        excludingRecycleFolder: URL? = nil,
        onProgress: @escaping (ScanProgress) -> Void = { _ in }
    ) async throws -> ScanReport {
        var candidatesBySize: [Int64: [ScanCandidate]] = [:]
        var visitedFiles: Set<URL> = []
        var issues = IssueLog()
        var progress = ProgressReporter(onProgress)
        let keys: [URLResourceKey] = [.isRegularFileKey, .isSymbolicLinkKey, .fileSizeKey]
        let keySet = Set(keys)

        progress.send(phase: .discovering, mediaCount: 0, force: true)

        let fileRoots = roots.filter(\.isFileURL)
        let uniqueRoots = Set(fileRoots.map { $0.standardizedFileURL.resolvingSymlinksInPath() })
        let recycleComponents = excludingRecycleFolder?.standardizedFileURL.pathComponents
        func isExcluded(_ url: URL) -> Bool {
            guard let recycleComponents else { return false }
            return url.pathComponents.starts(with: recycleComponents)
        }

        for root in uniqueRoots.sorted(by: pathOrder) {
            try Task.checkCancellation()

            // An enumerator can yield zero entries for a missing or inaccessible root.
            // Verify the root before trusting an empty scan.
            do {
                let values = try root.resourceValues(forKeys: [.isDirectoryKey])
                guard values.isDirectory == true else {
                    issues.record(root, "Kaynak bir klasör değil.")
                    continue
                }
            } catch {
                issues.record(root, error.localizedDescription)
                continue
            }

            guard !CleanupLocations.containsHoldingFolder(root), !isExcluded(root) else { continue }
            guard let entries = FileManager.default.enumerator(
                at: root,
                includingPropertiesForKeys: keys,
                options: [.skipsHiddenFiles, .skipsPackageDescendants],
                errorHandler: { url, error in
                    issues.record(url, error.localizedDescription)
                    return !Task.isCancelled
                }
            ) else {
                issues.record(root, "Klasör içeriği okunamadı.")
                continue
            }

            // Re-standardizing each entry can cost a network round trip per file.
            // The enumerator may spell the root differently (e.g. /private/var
            // for /var). Keep Foundation's path normalization for those aliases.
            let prefix = root.absoluteString.hasSuffix("/") ? root.absoluteString : root.absoluteString + "/"
            while let url = entries.nextObject() as? URL {
                try Task.checkCancellation()
                let path = url.absoluteString.hasPrefix(prefix) ? url.absoluteURL : url.standardizedFileURL
                if CleanupLocations.isHoldingFolder(url.lastPathComponent) || isExcluded(path) {
                    entries.skipDescendants()
                    continue
                }
                guard let kind = MediaKind.detect(fileExtension: url.pathExtension) else { continue }

                do {
                    let values = try url.resourceValues(forKeys: keySet)
                    guard values.isRegularFile == true, values.isSymbolicLink != true,
                          let size = values.fileSize, size > 0 else { continue }
                    guard visitedFiles.insert(path).inserted else { continue }
                    let file = ScanCandidate(url: path, root: root, kind: kind, byteCount: Int64(size))
                    candidatesBySize[file.byteCount, default: []].append(file)
                    progress.send(phase: .discovering, mediaCount: visitedFiles.count)
                } catch {
                    issues.record(url, error.localizedDescription)
                }
            }
        }

        let cache = cacheDirectory.flatMap { ScanCache(directory: $0) }
        let jobs = candidatesBySize.values.filter { $0.count > 1 }.flatMap { $0 }
        let candidateCount = jobs.count
        var comparedCount = 0, reused = 0
        var matches: [String: [MediaFile]] = [:]
        progress.send(
            phase: .comparing, mediaCount: visitedFiles.count,
            candidateCount: candidateCount, force: true
        )

        try await adaptiveReads(jobs, isReused: { $0.reused }) { candidate in
            try await digest(candidate, cache: cache)
        } consume: { candidate, result in
            switch result {
            case .success(let item):
                if item.reused { reused += 1 }
                let key = "\(candidate.byteCount):\(item.digest)"
                matches[key, default: []].append(item.file)
            case .failure(let error):
                issues.record(candidate.url, error.localizedDescription)
            }
            comparedCount += 1
            progress.send(
                phase: .comparing, mediaCount: visitedFiles.count,
                comparedCount: comparedCount, candidateCount: candidateCount
            )
        }

        var groups: [DuplicateGroup] = []
        for (key, files) in matches where files.count > 1 {
            groups.append(DuplicateGroup(id: key, files: files.sorted { pathOrder($0.url, $1.url) }))
        }

        try Task.checkCancellation()
        groups.sort {
            if $0.files[0].url == $1.files[0].url { return $0.id < $1.id }
            return pathOrder($0.files[0].url, $1.files[0].url)
        }
        progress.send(
            phase: .comparing, mediaCount: visitedFiles.count,
            comparedCount: comparedCount, candidateCount: candidateCount, force: true
        )
        let failed = await cache?.failed ?? (cacheDirectory != nil)
        return ScanReport(
            groups: groups, mediaCount: visitedFiles.count,
            issues: issues.entries, issueCount: issues.count,
            candidates: candidatesBySize.values.flatMap { $0 }, cache: cache,
            reusedDigests: reused, cacheUnavailable: failed
        )
    }

    private func digest(
        _ candidate: ScanCandidate, cache: ScanCache?
    ) async throws -> (digest: String, file: MediaFile, reused: Bool) {
        if let cache {
            let snapshot = try FileSnapshot(url: candidate.url)
            guard snapshot.byteCount == candidate.byteCount else { throw ReadError.changed }
            let file = MediaFile(url: candidate.url, scanRoot: candidate.root, kind: candidate.kind, snapshot: snapshot)
            if let key = await cache.key(for: file, purpose: "sha256"),
               let digest = await cache.read(String.self, key: key),
               digest.utf8.count == 64, digest.allSatisfy(\.isHexDigit) {
                guard try FileSnapshot(url: file.url) == snapshot else { throw ReadError.changed }
                return (digest, file, true)
            }
        }
        let (digest, file) = try autoreleasepool { try hash(candidate) }
        if let cache, let key = await cache.key(for: file, purpose: "sha256") {
            await cache.store(digest, key: key)
        }
        return (digest, file, false)
    }

    private func hash(_ candidate: ScanCandidate) throws -> (String, MediaFile) {
        // O_NOFOLLOW also rejects a symbolic link substituted after enumeration.
        let descriptor = candidate.url.withUnsafeFileSystemRepresentation { path in
            path.map { open($0, O_RDONLY | O_NOFOLLOW | O_NONBLOCK | O_CLOEXEC) } ?? -1
        }
        guard descriptor >= 0 else { throw posixError() }

        let handle = FileHandle(fileDescriptor: descriptor, closeOnDealloc: true)
        defer { try? handle.close() }

        let before = try FileSnapshot(descriptor: descriptor)
        guard before.byteCount == candidate.byteCount else { throw ReadError.changed }

        var hasher = SHA256()
        var totalRead: Int64 = 0
        while true {
            try Task.checkCancellation()
            let chunk = try autoreleasepool { try handle.read(upToCount: 1_048_576) }
            guard let data = chunk, !data.isEmpty else { break }
            totalRead += Int64(data.count)
            guard totalRead <= before.byteCount else { throw ReadError.changed }
            hasher.update(data: data)
        }

        let after = try FileSnapshot(descriptor: descriptor)
        let atPath = try FileSnapshot(url: candidate.url)
        guard totalRead == before.byteCount, before == after, before == atPath else {
            throw ReadError.changed
        }

        let digest = hasher.finalize().map { String(format: "%02x", $0) }.joined()
        return (digest, MediaFile(url: candidate.url, scanRoot: candidate.root, kind: candidate.kind, snapshot: after))
    }
}

private struct IssueLog {
    var entries: [ScanIssue] = []
    var count = 0

    mutating func record(_ url: URL, _ message: String) {
        count += 1
        if entries.count < 250 {
            entries.append(ScanIssue(url: url, message: message))
        }
    }
}

private struct ProgressReporter {
    private let clock = ContinuousClock()
    private var lastUpdate: ContinuousClock.Instant?
    private let publish: (ScanProgress) -> Void

    init(_ publish: @escaping (ScanProgress) -> Void) {
        self.publish = publish
    }

    mutating func send(
        phase: ScanProgress.Phase, mediaCount: Int,
        comparedCount: Int = 0, candidateCount: Int = 0, force: Bool = false
    ) {
        let now = clock.now
        if !force, let lastUpdate, lastUpdate.duration(to: now) < .milliseconds(150) { return }
        lastUpdate = now
        publish(ScanProgress(
            phase: phase, mediaCount: mediaCount,
            comparedCount: comparedCount, candidateCount: candidateCount
        ))
    }
}

private enum ReadError: LocalizedError {
    case changed

    var errorDescription: String? {
        "Dosya tarama sırasında değişti. Yeniden taramayı deneyin."
    }
}

func pathOrder(_ lhs: URL, _ rhs: URL) -> Bool {
    let left = lhs.path(percentEncoded: false)
    let right = rhs.path(percentEncoded: false)
    let order = left.localizedStandardCompare(right)
    if order == .orderedSame { return left < right }
    return order == .orderedAscending
}
