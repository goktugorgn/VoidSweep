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

    func entries() throws -> (valid: [CleanupEntry], unreadable: Int) {
        let files = try FileManager.default.contentsOfDirectory(
            at: directory, includingPropertiesForKeys: nil, options: [.skipsHiddenFiles]
        )
        var valid: [CleanupEntry] = []
        var unreadable = 0
        let decoder = JSONDecoder()
        for file in files where file.pathExtension == "json" {
            // An interrupted or copied record must never hide other entries or
            // authorize removal of a different record by its embedded ID.
            guard (try? FileSnapshot(url: file)) != nil,
                  let entry = try? decoder.decode(CleanupEntry.self, from: Data(contentsOf: file)),
                  file.lastPathComponent == location(entry.id).lastPathComponent,
                  entry.original.isFileURL, entry.destination?.isFileURL != false else {
                unreadable += 1
                continue
            }
            valid.append(entry)
        }
        return (valid, unreadable)
    }

    private func location(_ id: UUID) -> URL {
        directory.appending(path: "\(id.uuidString).json")
    }
}
