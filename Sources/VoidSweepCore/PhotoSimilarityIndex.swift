import Foundation

public struct PhotoSimilarityIndex: Sendable {
    public struct Progress: Sendable {
        public let completed: Int
        public let total: Int
    }

    private var variants: [Variant] = []
    private var issues: [ScanIssue] = []
    private var issueCount = 0

    public init(
        report: ScanReport, excluding removed: Set<URL> = [],
        onProgress: (Progress) -> Void = { _ in }
    ) throws {
        let exactPaths = Set(report.groups.flatMap { $0.files.map(\.id) })
        let exactPhotoGroups = report.groups.filter { $0.files.allSatisfy { $0.kind == .photo } }
        let singlePhotos = report.photos.filter { !exactPaths.contains($0.url) && !removed.contains($0.url) }
        let total = exactPhotoGroups.count + singlePhotos.count
        var completed = 0
        onProgress(Progress(completed: completed, total: total))
        let clock = ContinuousClock()
        var lastProgress = clock.now

        func advance() {
            completed += 1
            let now = clock.now
            if completed == total || lastProgress.duration(to: now) >= .milliseconds(150) {
                onProgress(Progress(completed: completed, total: total))
                lastProgress = now
            }
        }

        for group in exactPhotoGroups {
            try Task.checkCancellation()
            defer { advance() }
            var lastIssue: ScanIssue?
            for file in group.files where !removed.contains(file.id) {
                do {
                    let fingerprint = try autoreleasepool { try PhotoFingerprint.read(file) }
                    variants.append(Variant(id: group.id, files: group.files, fingerprint: fingerprint))
                    lastIssue = nil
                    break
                } catch is CancellationError {
                    throw CancellationError()
                } catch {
                    lastIssue = ScanIssue(url: file.url, message: error.localizedDescription)
                }
            }
            if let lastIssue { record(lastIssue) }
        }

        for candidate in singlePhotos {
            try Task.checkCancellation()
            defer { advance() }
            do {
                let snapshot = try FileSnapshot(url: candidate.url)
                guard snapshot.byteCount == candidate.byteCount else {
                    record(ScanIssue(url: candidate.url, message: "Fotoğrafın boyutu taramadan sonra değişti."))
                    continue
                }
                let file = MediaFile(url: candidate.url, scanRoot: candidate.root, kind: .photo, snapshot: snapshot)
                let fingerprint = try autoreleasepool { try PhotoFingerprint.read(file) }
                variants.append(Variant(id: file.id.absoluteString, files: [file], fingerprint: fingerprint))
            } catch is CancellationError {
                throw CancellationError()
            } catch {
                record(ScanIssue(url: candidate.url, message: error.localizedDescription))
            }
        }

        try Task.checkCancellation()
    }

    public mutating func refreshRestoredFiles(from cleanup: CleanupResult) {
        for index in variants.indices {
            variants[index].files = variants[index].files.map { $0.refreshingSnapshot(from: cleanup) }
        }
    }

    public func results(
        from report: ScanReport, threshold requestedThreshold: Int, excluding removed: Set<URL> = []
    ) throws -> ScanReport {
        try Task.checkCancellation()
        let threshold = min(100, max(10, requestedThreshold))
        let exact = report.excluding(removed)
        guard threshold < 100 else { return exact }

        let available = variants.compactMap { variant -> AvailableVariant? in
            let files = removed.isEmpty ? variant.files : variant.files.filter { !removed.contains($0.id) }
            guard let first = files.first else { return nil }
            let best = files.dropFirst().reduce(first) { current, candidate in
                DuplicateGroup.prefer(candidate, over: current) ? candidate : current
            }
            return AvailableVariant(id: variant.id, files: files, best: best, fingerprint: variant.fingerprint)
        }
        .sorted {
            if DuplicateGroup.prefer($0.best, over: $1.best) { return true }
            if DuplicateGroup.prefer($1.best, over: $0.best) { return false }
            return pathOrder($0.best.url, $1.best.url)
        }

        var anchors = HammingIndex(radius: PhotoFingerprint.maximumHashDistance(at: threshold))
        var clusters: [Cluster] = []
        for version in available {
            try Task.checkCancellation()
            var match: (index: Int, score: Int)?
            for index in anchors.matches(version.fingerprint.hash) {
                let score = version.fingerprint.score(comparedTo: clusters[index].anchor.fingerprint)
                guard score >= threshold else { continue }
                if let current = match, score < current.score || (score == current.score && index > current.index) {
                    continue
                }
                match = (index, score)
            }

            if let match {
                clusters[match.index].members.append(version)
                clusters[match.index].minimumScore = min(clusters[match.index].minimumScore, match.score)
            } else {
                anchors.insert(version.fingerprint.hash)
                clusters.append(Cluster(anchor: version))
            }
        }

        var includedInSimilar: Set<String> = []
        var similar: [DuplicateGroup] = []
        for cluster in clusters where !cluster.members.isEmpty {
            try Task.checkCancellation()
            let versions = [cluster.anchor] + cluster.members
            includedInSimilar.formUnion(versions.map(\.id))
            let files = versions.flatMap { version in
                [version.best] + version.files.filter { $0.id != version.best.id }
            }
            similar.append(DuplicateGroup(
                id: "similar:" + cluster.anchor.id, files: files,
                match: .similar(minimumScore: cluster.minimumScore)
            ))
        }
        let exactOnly = exact.groups.filter { !includedInSimilar.contains($0.id) }
        return exact.replacingGroups(similar + exactOnly, addingIssues: issues, issueCount: issueCount)
    }

    private mutating func record(_ issue: ScanIssue) {
        issueCount += 1
        if issues.count < 250 { issues.append(issue) }
    }
}

private struct Variant: Sendable {
    let id: String
    var files: [MediaFile]
    let fingerprint: PhotoFingerprint

    init(id: String, files: [MediaFile], fingerprint: PhotoFingerprint) {
        self.id = id
        self.files = files.map { file in
            var file = file
            file.photoQuality = fingerprint.quality
            return file
        }
        self.fingerprint = fingerprint
    }
}

private struct AvailableVariant {
    let id: String
    let files: [MediaFile]
    let best: MediaFile
    let fingerprint: PhotoFingerprint
}

private struct Cluster {
    let anchor: AvailableVariant
    var members: [AvailableVariant] = []
    var minimumScore = 99
}

// With at most r different bits, at least one of r + 1 disjoint blocks
// must be identical. For wider radii, short blocks yield too many hits,
// so compare the contiguous hashes directly instead of building buckets.
struct HammingIndex {
    private let radius: Int
    private let blockWidth: Int
    private var blocks: [[UInt64: [Int]]]
    private var hashes: [UInt64] = []

    init(radius: Int) {
        self.radius = radius
        blockWidth = 63 / (radius + 1)
        blocks = Array(repeating: [:], count: radius <= 4 ? radius + 1 : 0)
    }

    private func key(_ hash: UInt64, block: Int) -> UInt64 {
        (hash >> (block * blockWidth)) & ((1 << blockWidth) - 1)
    }

    mutating func insert(_ hash: UInt64) {
        for block in blocks.indices {
            let value = key(hash, block: block)
            blocks[block][value, default: []].append(hashes.count)
        }
        hashes.append(hash)
    }

    func matches(_ hash: UInt64) -> [Int] {
        if blocks.isEmpty {
            return hashes.indices.filter { (hashes[$0] ^ hash).nonzeroBitCount <= radius }
        }
        var matches = Set<Int>()
        for block in blocks.indices {
            guard let candidates = blocks[block][key(hash, block: block)] else { continue }
            for index in candidates where (hashes[index] ^ hash).nonzeroBitCount <= radius {
                matches.insert(index)
            }
        }
        return Array(matches)
    }
}
