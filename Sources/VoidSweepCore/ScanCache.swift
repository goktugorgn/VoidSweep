import CryptoKit
import Darwin
import Foundation
import SQLite3

/// A disposable local index. No filenames, thumbnails, review marks or undo data.
actor ScanCache {
    private let db: OpaquePointer
    private var volumes: [dev_t: String] = [:]
    private(set) var failed = false

    init?(directory: URL) {
        guard (try? FileManager.default.createDirectory(
            at: directory, withIntermediateDirectories: true, attributes: [.posixPermissions: 0o700]
        )) != nil else { return nil }
        var handle: OpaquePointer?
        // macOS exposes temporary directories under both /var and /private/var.
        // Canonicalize the parent but never follow a link at the database itself.
        guard let parent = realpath(directory.path(percentEncoded: false), nil) else { return nil }
        defer { free(parent) }
        let file = String(cString: parent) + "/analysis.sqlite"
        let flags = SQLITE_OPEN_READWRITE | SQLITE_OPEN_CREATE | SQLITE_OPEN_NOFOLLOW
        guard sqlite3_open_v2(file, &handle, flags, nil) == SQLITE_OK, let handle else {
            sqlite3_close(handle)
            return nil
        }
        sqlite3_busy_timeout(handle, 500)
        let schema = """
            PRAGMA journal_mode=WAL;
            PRAGMA synchronous=NORMAL;
            PRAGMA trusted_schema=OFF;
            CREATE TABLE IF NOT EXISTS analysis (
                slot TEXT PRIMARY KEY, stamp TEXT NOT NULL, value BLOB NOT NULL
            ) WITHOUT ROWID;
            """
        guard sqlite3_exec(handle, schema, nil, nil, nil) == SQLITE_OK else {
            sqlite3_close(handle)
            return nil
        }
        db = handle
    }

    isolated deinit { sqlite3_close(db) }

    struct Key: Sendable {
        let slot: String
        let stamp: String
    }

    func key(for file: MediaFile, purpose: String) -> Key? {
        guard !failed else { return nil }
        let s = file.snapshot
        guard s.inode != 0 else { return nil }
        if volumes[s.device] == nil {
            guard let volume = try? MountedVolume.read(file.url) else { return nil }
            // Network mounts may get a new device number after reconnecting.
            // Scope entries to the share and mount path, not just the file path.
            volumes[s.device] = [
                volume.fileSystem, volume.source, volume.volumeUUID ?? "", volume.root.absoluteString,
                volume.isLocal ? String(s.device) : "network"
            ].joined(separator: "\u{0}")
        }
        guard let volume = volumes[s.device] else { return nil }
        let path = purpose + "\u{0}" + volume + "\u{0}" + file.url.absoluteString
        let identity = "\(s.inode):\(s.byteCount):\(s.modifiedSeconds):\(s.modifiedNanoseconds)"
            + ":\(s.changedSeconds):\(s.changedNanoseconds)"
        return Key(slot: Self.hash(Data(path.utf8)), stamp: identity)
    }

    private static func hash(_ data: Data) -> String {
        Data(SHA256.hash(data: data)).base64EncodedString()
    }

    private func checksum(_ key: Key, _ payload: Data) -> Data {
        Data(SHA256.hash(data: Data((key.slot + key.stamp).utf8) + payload))
    }

    func read<T: Decodable & Sendable>(_ type: T.Type, key: Key) -> T? {
        var statement: OpaquePointer?
        let sql = "SELECT value FROM analysis WHERE slot=? AND stamp=? AND length(value) BETWEEN 33 AND 65536"
        guard sqlite3_prepare_v2(db, sql, -1, &statement, nil) == SQLITE_OK else {
            failed = true
            return nil
        }
        defer { sqlite3_finalize(statement) }
        bind(key, to: statement)
        let rc = sqlite3_step(statement)
        guard rc == SQLITE_ROW, let bytes = sqlite3_column_blob(statement, 0) else {
            if rc != SQLITE_DONE { failed = true }
            return nil
        }
        let data = Data(bytes: bytes, count: Int(sqlite3_column_bytes(statement, 0)))
        let payload = Data(data.dropFirst(32))
        guard data.prefix(32) == checksum(key, payload) else { return nil }
        return try? JSONDecoder().decode(type, from: payload)
    }

    func store<T: Encodable & Sendable>(_ value: T, key: Key) {
        guard let payload = try? JSONEncoder().encode(value) else { return }
        let data = checksum(key, payload) + payload
        var statement: OpaquePointer?
        let sql = "INSERT OR REPLACE INTO analysis(slot,stamp,value) VALUES (?,?,?)"
        guard sqlite3_prepare_v2(db, sql, -1, &statement, nil) == SQLITE_OK else {
            failed = true
            return
        }
        defer { sqlite3_finalize(statement) }
        bind(key, to: statement)
        data.withUnsafeBytes { bytes in
            let transient = unsafeBitCast(-1, to: sqlite3_destructor_type.self)
            if sqlite3_bind_blob(statement, 3, bytes.baseAddress, Int32(bytes.count), transient) != SQLITE_OK
                || sqlite3_step(statement) != SQLITE_DONE { failed = true }
        }
    }

    private func bind(_ key: Key, to statement: OpaquePointer?) {
        let transient = unsafeBitCast(-1, to: sqlite3_destructor_type.self)
        sqlite3_bind_text(statement, 1, key.slot, -1, transient)
        sqlite3_bind_text(statement, 2, key.stamp, -1, transient)
    }
}
