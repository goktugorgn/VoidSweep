import Foundation

public struct MediaFile: Identifiable, Sendable {
    public var id: URL { url }
    public let url: URL
    let scanRoot: URL
    public let kind: MediaKind
    let snapshot: FileSnapshot

    public var byteCount: Int64 { snapshot.byteCount }
    public var modificationDate: Date { snapshot.modificationDate }

    public var name: String { url.lastPathComponent }
    public var filenameFormat: String { url.pathExtension.uppercased() }
}

public struct DuplicateGroup: Identifiable, Sendable {
    public let id: String
    public let files: [MediaFile]

    public var byteCount: Int64 { files[0].byteCount }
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

    public func refreshingFiles(from cleanup: CleanupResult) -> ScanReport {
        let updated = groups.map { group in
            DuplicateGroup(id: group.id, files: group.files.map { file in
                guard let snapshot = cleanup.restoredSnapshots[file.id] else { return file }
                return MediaFile(url: file.url, scanRoot: file.scanRoot, kind: file.kind, snapshot: snapshot)
            })
        }
        return ScanReport(groups: updated, mediaCount: mediaCount, issues: issues, issueCount: issueCount)
    }

    public func excluding(_ urls: Set<URL>) -> ScanReport {
        let visibleGroups = groups.compactMap { group -> DuplicateGroup? in
            let remaining = group.files.filter { !urls.contains($0.id) }
            guard remaining.count > 1 else { return nil }
            return DuplicateGroup(id: group.id, files: remaining)
        }
        return ScanReport(groups: visibleGroups, mediaCount: mediaCount, issues: issues, issueCount: issueCount)
    }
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
