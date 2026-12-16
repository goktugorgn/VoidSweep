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
