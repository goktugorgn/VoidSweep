import Foundation

public struct MediaFile: Identifiable, Sendable {
    public var id: URL { url }
    public let url: URL
    let scanRoot: URL
    public let kind: MediaKind
    let snapshot: FileSnapshot
    var photoQuality: PhotoQuality?

    public var byteCount: Int64 { snapshot.byteCount }
    public var modificationDate: Date { snapshot.modificationDate }

    public var name: String { url.lastPathComponent }
    public var filenameFormat: String { url.pathExtension.uppercased() }

    func refreshingSnapshot(from cleanup: CleanupResult) -> Self {
        guard let latest = cleanup.restoredSnapshots[id], snapshot.matchesAfterMove(latest) else { return self }
        return Self(url: url, scanRoot: scanRoot, kind: kind, snapshot: latest, photoQuality: photoQuality)
    }
}

struct PhotoQuality: Comparable, Sendable, Codable {
    let pixels: UInt64
    let formatPreference: Int
    let bitDepth: Int

    static func < (lhs: Self, rhs: Self) -> Bool {
        (lhs.pixels, lhs.formatPreference, lhs.bitDepth) < (rhs.pixels, rhs.formatPreference, rhs.bitDepth)
    }
}

public struct DuplicateGroup: Identifiable, Sendable {
    public enum Match: Equatable, Sendable {
        case exact
        case similar(minimumScore: Int)
        case motion(minimumScore: Int)
    }

    public let id: String
    public let files: [MediaFile]
    public internal(set) var match: Match = .exact

    public var byteCount: Int64 { files[0].byteCount }

    static func prefer(_ candidate: MediaFile, over current: MediaFile) -> Bool {
        if candidate.photoQuality != current.photoQuality {
            guard let incoming = candidate.photoQuality else { return false }
            return current.photoQuality.map { incoming > $0 } ?? true
        }
        let next = candidate.snapshot
        let best = current.snapshot
        return (next.modifiedSeconds, next.modifiedNanoseconds) > (best.modifiedSeconds, best.modifiedNanoseconds)
    }
}

public struct ScanIssue: Identifiable, Sendable {
    public let id = UUID()
    public let url: URL
    public let message: String
}

public struct ScanReport: Sendable {
    public let groups: [DuplicateGroup]
    public let mediaCount: Int
    public let issues: [ScanIssue]
    public let issueCount: Int
    var candidates: [ScanCandidate] = []
    var cache: ScanCache?
    public internal(set) var reusedDigests = 0
    public internal(set) var reusedVisuals = 0
    public internal(set) var cacheUnavailable = false

    public func refreshingFiles(from cleanup: CleanupResult) -> ScanReport {
        let updated = groups.map { group in
            DuplicateGroup(id: group.id, files: group.files.map { $0.refreshingSnapshot(from: cleanup) }, match: group.match)
        }
        return replacingGroups(updated)
    }

    public func excluding(_ urls: Set<URL>) -> ScanReport {
        guard !urls.isEmpty else { return self }
        let visibleGroups = groups.compactMap { group -> DuplicateGroup? in
            let remaining = group.files.filter { !urls.contains($0.id) }
            guard remaining.count > 1 else { return nil }
            return DuplicateGroup(id: group.id, files: remaining, match: group.match)
        }
        return replacingGroups(visibleGroups)
    }

    func replacingGroups(_ groups: [DuplicateGroup], addingIssues additional: [ScanIssue] = [], issueCount count: Int = 0) -> Self {
        Self(groups: groups, mediaCount: mediaCount, issues: Array((issues + additional).prefix(250)),
             issueCount: issueCount + count, candidates: candidates, cache: cache,
             reusedDigests: reusedDigests, reusedVisuals: reusedVisuals, cacheUnavailable: cacheUnavailable)
    }
}

struct ScanCandidate: Sendable {
    let url: URL
    let root: URL
    let kind: MediaKind
    let byteCount: Int64
}

public struct ScanProgress: Sendable {
    public enum Phase: Sendable {
        case discovering
        case comparing
    }

    public let phase: Phase
    public let mediaCount: Int
    public let comparedCount: Int
    public let candidateCount: Int
}
