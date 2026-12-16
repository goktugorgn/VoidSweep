import Darwin
import Foundation

public struct CleanupBatch: Identifiable, Sendable {
    public let id: UUID
    public let date: Date
    public let remainingCount: Int
}

struct CleanupEntry: Codable, Sendable {
    let id: UUID
    let batchID: UUID
    let date: Date
    let original: URL
    let volume: MountedVolume
    let snapshot: FileSnapshot
    var destination: URL?
    var trashBookmark: Data?
}

struct CleanupJournal: Sendable {
    let directory: URL

    func withLock<T>(_ work: () throws -> T) throws -> T {
        try FileManager.default.createDirectory(
            at: directory, withIntermediateDirectories: true,
            attributes: [.posixPermissions: 0o700]
        )
        let descriptor = directory.appending(path: "lock").withUnsafeFileSystemRepresentation { path in
            guard let path else { errno = EINVAL; return Int32(-1) }
            return open(path, O_RDWR | O_CREAT | O_NOFOLLOW | O_CLOEXEC, 0o600)
        }
        guard descriptor >= 0 else { throw posixError() }
        defer { close(descriptor) }
        guard flock(descriptor, LOCK_EX) == 0 else { throw posixError() }
        return try work()
    }

    func save(_ entry: CleanupEntry) throws {
        try JSONEncoder().encode(entry).write(to: location(entry.id), options: [.atomic])
    }

    func remove(_ entry: CleanupEntry) throws {
        try FileManager.default.removeItem(at: location(entry.id))
    }

    func entries() throws -> [CleanupEntry] {
        try FileManager.default.contentsOfDirectory(
            at: directory, includingPropertiesForKeys: nil, options: [.skipsHiddenFiles]
        )
        .filter { $0.pathExtension == "json" }
        .map { try JSONDecoder().decode(CleanupEntry.self, from: Data(contentsOf: $0)) }
    }

    private func location(_ id: UUID) -> URL {
        directory.appending(path: "\(id.uuidString).json")
    }
}
