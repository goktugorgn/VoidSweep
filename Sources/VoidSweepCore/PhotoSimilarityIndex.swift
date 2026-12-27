import Foundation

public struct PhotoSimilarityIndex: Sendable {
    public struct Progress: Sendable {
        public let completed: Int
        public let total: Int
    }

    private var variants: [Variant] = []
    private var issues: [ScanIssue] = []
    private var issueCount = 0

    public private(set) var reusedVisuals = 0
    private var cacheUnavailable = false

    public init(
        report: ScanReport, excluding removed: Set<URL> = [],
        onProgress: (Progress) -> Void = { _ in }
    ) async throws {
        let exactPaths = Set(report.groups.flatMap { $0.files.map(\.id) })
        var jobs = report.groups.compactMap { group -> VisualJob? in
            guard let first = group.files.first,
                  group.files.allSatisfy({ $0.kind == first.kind }),
                  group.files.contains(where: { !removed.contains($0.id) }) else { return nil }
            return .group(group)
        }
        for candidate in report.candidates where !exactPaths.contains(candidate.url) && !removed.contains(candidate.url) {
            jobs.append(.single(candidate))
        }
        let total = jobs.count
        var completed = 0
        onProgress(Progress(completed: completed, total: total))
        var lastProgress = ContinuousClock.now
        let cache = report.cache
        try await adaptiveReads(jobs, workload: .visual, isReused: { $0.reused }) { job in
            try await job.prepare(excluding: removed, cache: cache)
        } consume: { job, result in
            switch result {
            case .success(let prepared):
                variants.append(prepared.variant)
                if prepared.reused { reusedVisuals += 1 }
            case .failure(let error):
                if let issue = error as? VisualIssue {
                    record(issue.issue)
                } else {
                    record(ScanIssue(url: job.url, message: error.localizedDescription))
                }
            }
            completed += 1
            let now = ContinuousClock.now
            if completed == 1 || completed == total || lastProgress.duration(to: now) >= .milliseconds(150) {
                onProgress(Progress(completed: completed, total: total))
                lastProgress = now
            }
        }
        cacheUnavailable = await cache?.failed ?? false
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

        let stills = try cluster(available.filter { !$0.fingerprint.isMotion }, threshold: threshold,
                                 radius: PhotoFingerprint.maximumHashDistance(at: threshold))
        let motion = try cluster(available.filter { $0.fingerprint.isMotion }, threshold: threshold,
                                 radius: MediaFingerprint.motionRadius(at: threshold))
        var includedInSimilar: Set<String> = []
        var similar: [DuplicateGroup] = []
        for cluster in stills + motion where !cluster.members.isEmpty {
            try Task.checkCancellation()
            let versions = [cluster.anchor] + cluster.members
            includedInSimilar.formUnion(versions.map(\.id))
            let files = versions.flatMap { version in
                [version.best] + version.files.filter { $0.id != version.best.id }
            }
            similar.append(DuplicateGroup(
                id: "similar:" + cluster.anchor.id, files: files,
                match: cluster.anchor.fingerprint.isMotion
                    ? .motion(minimumScore: cluster.minimumScore)
                    : .similar(minimumScore: cluster.minimumScore)
            ))
        }
        let exactOnly = exact.groups.filter { !includedInSimilar.contains($0.id) }
        var result = exact.replacingGroups(similar + exactOnly, addingIssues: issues, issueCount: issueCount)
        result.reusedVisuals = reusedVisuals
        result.cacheUnavailable = result.cacheUnavailable || cacheUnavailable
        return result
    }

    private func cluster(_ available: [AvailableVariant], threshold: Int, radius: Int) throws -> [Cluster] {
        var anchors = HammingIndex(radius: radius)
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
        return clusters
    }

    private mutating func record(_ issue: ScanIssue) {
        issueCount += 1
        if issues.count < 250 { issues.append(issue) }
    }
}

private struct VisualIssue: Error {
    let issue: ScanIssue
}

private enum VisualJob: Sendable {
    case group(DuplicateGroup)
    case single(ScanCandidate)

    var url: URL {
        switch self {
        case .group(let group): group.files[0].url
        case .single(let candidate): candidate.url
        }
    }

    func prepare(excluding removed: Set<URL>, cache: ScanCache?) async throws -> (variant: Variant, reused: Bool) {
        let files: [MediaFile]
        let id: String
        switch self {
        case .group(let group):
            files = group.files
            id = group.id
        case .single(let candidate):
            let snapshot = try FileSnapshot(url: candidate.url)
            guard snapshot.byteCount == candidate.byteCount else { throw FingerprintError.changed }
            files = [MediaFile(url: candidate.url, scanRoot: candidate.root, kind: candidate.kind, snapshot: snapshot)]
            id = candidate.url.absoluteString
        }

        var failure = ScanIssue(url: url, message: FingerprintError.unreadable.localizedDescription)
        for file in files where !removed.contains(file.id) {
            do {
                try Task.checkCancellation()
                // Older WebP entries contain only the primary image, even for animations.
                let purpose = file.filenameFormat == "WEBP" ? "visual-webp-v2" : "visual-v1"
                let key = await cache?.key(for: file, purpose: purpose)
                if let cache, let key,
                   let fingerprint = await cache.read(MediaFingerprint.self, key: key), fingerprint.isValid {
                    guard try FileSnapshot(url: file.url) == file.snapshot else { throw FingerprintError.changed }
                    return (Variant(id: id, files: files, fingerprint: fingerprint), true)
                }
                let fingerprint = try await MediaFingerprint.read(file)
                if let cache, let key { await cache.store(fingerprint, key: key) }
                return (Variant(id: id, files: files, fingerprint: fingerprint), false)
            } catch is CancellationError {
                throw CancellationError()
            } catch {
                failure = ScanIssue(url: file.url, message: error.localizedDescription)
            }
        }
        throw VisualIssue(issue: failure)
    }
}

private struct Variant: Sendable {
    let id: String
    var files: [MediaFile]
    let fingerprint: MediaFingerprint

    init(id: String, files: [MediaFile], fingerprint: MediaFingerprint) {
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
    let fingerprint: MediaFingerprint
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
