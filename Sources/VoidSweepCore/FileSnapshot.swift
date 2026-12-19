import Darwin
import Foundation

struct FileSnapshot: Codable, Equatable, Sendable {
    let device: dev_t
    let inode: ino_t
    let byteCount: Int64
    let modifiedSeconds: Int
    let modifiedNanoseconds: Int
    let changedSeconds: Int
    let changedNanoseconds: Int

    var modificationDate: Date {
        Date(timeIntervalSince1970: Double(modifiedSeconds) + Double(modifiedNanoseconds) / 1_000_000_000)
    }

    func matchesAfterMove(_ other: FileSnapshot) -> Bool {
        inode == other.inode
            && byteCount == other.byteCount
            && modifiedSeconds == other.modifiedSeconds
            && modifiedNanoseconds == other.modifiedNanoseconds
    }

    init(descriptor: Int32) throws {
        var information = stat()
        guard fstat(descriptor, &information) == 0 else { throw posixError() }
        try self.init(information)
    }

    init(url: URL) throws {
        var information = stat()
        let result = url.withUnsafeFileSystemRepresentation { path in
            path.map { lstat($0, &information) } ?? -1
        }
        guard result == 0 else { throw posixError() }
        try self.init(information)
    }

    // Anchor the final identity check and unlink to the same open directory.
    // unlinkat with flags 0 cannot recursively remove a directory.
    func deleteFile(at url: URL) throws {
        let directory = url.deletingLastPathComponent().withUnsafeFileSystemRepresentation { path in
            path.map { open($0, O_RDONLY | O_DIRECTORY | O_NOFOLLOW | O_CLOEXEC) } ?? -1
        }
        guard directory >= 0 else { throw posixError() }
        defer { close(directory) }
        try url.lastPathComponent.withCString { name in
            var information = stat()
            guard fstatat(directory, name, &information, AT_SYMLINK_NOFOLLOW) == 0 else { throw posixError() }
            guard try FileSnapshot(information) == self else { throw CleanupError.stalePhoto }
            guard unlinkat(directory, name, 0) == 0 else { throw posixError() }
        }
    }

    private init(_ information: stat) throws {
        guard information.st_mode & S_IFMT == S_IFREG else { throw CocoaError(.fileReadUnknown) }
        device = information.st_dev
        inode = information.st_ino
        byteCount = information.st_size
        modifiedSeconds = information.st_mtimespec.tv_sec
        modifiedNanoseconds = information.st_mtimespec.tv_nsec
        changedSeconds = information.st_ctimespec.tv_sec
        changedNanoseconds = information.st_ctimespec.tv_nsec
    }
}

func posixError() -> POSIXError {
    POSIXError(POSIXErrorCode(rawValue: errno) ?? .EIO)
}
