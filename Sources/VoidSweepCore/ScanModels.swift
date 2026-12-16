import Foundation

public struct PhotoFile: Identifiable, Sendable {
    public var id: URL { url }
    public let url: URL
    public let byteCount: Int64
    public let modificationDate: Date

    public var name: String { url.lastPathComponent }
}

public struct DuplicateGroup: Identifiable, Sendable {
    public let id: String
    public let files: [PhotoFile]

    public var byteCount: Int64 { files[0].byteCount }
}

public struct ScanIssue: Identifiable, Sendable {
    public let id = UUID()
    public let url: URL
    public let message: String
}

public struct ScanReport: Sendable {
    public let groups: [DuplicateGroup]
    public let photoCount: Int
    public let issues: [ScanIssue]
    public let issueCount: Int
}

public struct ScanProgress: Sendable {
    public enum Phase: Sendable {
        case discovering
        case comparing
    }

    public let phase: Phase
    public let photoCount: Int
    public let comparedCount: Int
    public let candidateCount: Int
}
