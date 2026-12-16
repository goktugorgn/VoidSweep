import CryptoKit
import Darwin
import Foundation
import UniformTypeIdentifiers

public struct ExactDuplicateScanner: Sendable {
    public init() {}

    public func scan(
        roots: [URL],
        excludingRecycleFolder: URL? = nil,
        onProgress: @escaping (ScanProgress) -> Void = { _ in }
    ) throws -> ScanReport {
        var candidatesBySize: [Int64: [Candidate]] = [:]
        var visitedFiles: Set<URL> = []
        var issues = IssueLog()
        var progress = ProgressReporter(onProgress)
        let keys: [URLResourceKey] = [.isRegularFileKey, .isSymbolicLinkKey, .fileSizeKey]
        let keySet = Set(keys)

        progress.send(phase: .discovering, photoCount: 0, force: true)

        let fileRoots = roots.filter(\.isFileURL)
        let uniqueRoots = Set(fileRoots.map { $0.standardizedFileURL.resolvingSymlinksInPath() })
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

            guard !CleanupLocations.containsHoldingFolder(root),
                  !CleanupLocations.contains(root, in: excludingRecycleFolder) else { continue }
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

            for case let url as URL in entries {
                try Task.checkCancellation()
                if CleanupLocations.isHoldingFolder(url.lastPathComponent)
                    || CleanupLocations.contains(url, in: excludingRecycleFolder) {
                    entries.skipDescendants()
                    continue
                }
                guard ImageTypes.accepts(url) else { continue }

                do {
                    let values = try url.resourceValues(forKeys: keySet)
                    guard values.isRegularFile == true, values.isSymbolicLink != true,
                          let size = values.fileSize, size > 0,
                          visitedFiles.insert(url.standardizedFileURL).inserted else {
                        continue
                    }

                    let file = Candidate(url: url.standardizedFileURL, root: root, byteCount: Int64(size))
                    candidatesBySize[file.byteCount, default: []].append(file)
                    progress.send(phase: .discovering, photoCount: visitedFiles.count)
                } catch {
                    issues.record(url, error.localizedDescription)
                }
            }
        }

        let buckets = candidatesBySize.values.filter { $0.count > 1 }
        let candidateCount = buckets.reduce(0) { $0 + $1.count }
        var groups: [DuplicateGroup] = []
        var comparedCount = 0

        progress.send(
            phase: .comparing, photoCount: visitedFiles.count,
            candidateCount: candidateCount, force: true
        )

        for bucket in buckets {
            try Task.checkCancellation()
            var matches: [String: [PhotoFile]] = [:]
            for candidate in bucket {
                try Task.checkCancellation()
                do {
                    let (digest, photo) = try hash(candidate)
                    matches[digest, default: []].append(photo)
                } catch is CancellationError {
                    throw CancellationError()
                } catch {
                    issues.record(candidate.url, error.localizedDescription)
                }

                comparedCount += 1
                progress.send(
                    phase: .comparing, photoCount: visitedFiles.count,
                    comparedCount: comparedCount, candidateCount: candidateCount
                )
            }

            for (digest, files) in matches where files.count > 1 {
                groups.append(DuplicateGroup(id: digest, files: files.sorted { pathOrder($0.url, $1.url) }))
            }
        }

        try Task.checkCancellation()
        groups.sort {
            if $0.files[0].url == $1.files[0].url { return $0.id < $1.id }
            return pathOrder($0.files[0].url, $1.files[0].url)
        }
        progress.send(
            phase: .comparing, photoCount: visitedFiles.count,
            comparedCount: comparedCount, candidateCount: candidateCount, force: true
        )
        return ScanReport(
            groups: groups, photoCount: visitedFiles.count,
            issues: issues.entries, issueCount: issues.count
        )
    }

    private func hash(_ candidate: Candidate) throws -> (String, PhotoFile) {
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
            guard let data = try handle.read(upToCount: 1_048_576), !data.isEmpty else { break }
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
        return (digest, PhotoFile(url: candidate.url, scanRoot: candidate.root, snapshot: after))
    }
}

private struct Candidate {
    let url: URL
    let root: URL
    let byteCount: Int64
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
        phase: ScanProgress.Phase, photoCount: Int,
        comparedCount: Int = 0, candidateCount: Int = 0, force: Bool = false
    ) {
        let now = clock.now
        if !force, let lastUpdate, lastUpdate.duration(to: now) < .milliseconds(150) { return }
        lastUpdate = now
        publish(ScanProgress(
            phase: phase, photoCount: photoCount,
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

private func pathOrder(_ lhs: URL, _ rhs: URL) -> Bool {
    let left = lhs.path(percentEncoded: false)
    let right = rhs.path(percentEncoded: false)
    let order = left.localizedStandardCompare(right)
    if order == .orderedSame { return left < right }
    return order == .orderedAscending
}

private enum ImageTypes {
    // Core photo formats should work even when Launch Services is unavailable.
    static let photoExtensions: Set<String> = [
        "avif", "bmp", "gif", "heic", "heics", "heif", "hif", "ico", "j2c", "j2k",
        "jp2", "jpe", "jpeg", "jpg", "jxl", "png", "psd", "tif", "tiff", "webp",
        "3fr", "arw", "cr2", "cr3", "dcr", "dng", "erf", "fff", "iiq", "kdc",
        "mef", "mos", "mrw", "nef", "nrw", "orf", "pef", "raf", "raw", "rw2", "rwl",
        "sr2", "srf", "srw", "x3f"
    ]

    static func accepts(_ url: URL) -> Bool {
        let fileExtension = url.pathExtension.lowercased()
        guard !fileExtension.isEmpty else { return false }
        return photoExtensions.contains(fileExtension)
            || UTType(filenameExtension: fileExtension)?.conforms(to: .image) == true
    }
}
