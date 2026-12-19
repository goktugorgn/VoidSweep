import Darwin
import Foundation

public enum NASCleanupDestination: String, CaseIterable, Identifiable, Sendable {
    // Preserve the preference written by VoidSweep 0.2.0.
    case shareRecycle = "synologyRecycle"
    case holdingFolder

    public var id: Self { self }
    public var title: String {
        switch self {
        case .shareRecycle: "Paylaşımın Çöp Kutusu"
        case .holdingFolder: "VoidSweep ayırma klasörü"
        }
    }
}

struct CleanupLocations {
    static let recycleName = "#recycle"
    static let holdingName = ".VoidSweep-Quarantine"
    static let customRecycleSubdirectory = ".VoidSweep-Recycle"
    private static let excludedFolderNames: Set<String> = [
        recycleName, holdingName.lowercased(), customRecycleSubdirectory.lowercased(), ".trash", ".trashes", "@eadir"
    ]

    static func isHoldingFolder(_ name: String) -> Bool {
        excludedFolderNames.contains(name.lowercased())
    }

    static func containsHoldingFolder(_ url: URL) -> Bool {
        url.pathComponents.contains(where: isHoldingFolder)
    }

    static func contains(_ url: URL, in folder: URL?) -> Bool {
        guard let folder else { return false }
        return url.standardizedFileURL.pathComponents.starts(with: folder.standardizedFileURL.pathComponents)
    }

    static func verifyDirectory(_ url: URL) throws {
        let canonicalPath = url.resolvingSymlinksInPath().path(percentEncoded: false)
        guard canonicalPath == url.path(percentEncoded: false),
              try url.resourceValues(forKeys: [.isDirectoryKey]).isDirectory == true else {
            throw CleanupError.changedDirectory
        }
    }

    static func move(_ source: URL, to destination: URL) throws {
        // Darwin renames avoid copies and reject conflicting destinations on supporting volumes.
        let result = source.withUnsafeFileSystemRepresentation { from in
            destination.withUnsafeFileSystemRepresentation { to in
                guard let from, let to else { errno = EINVAL; return Int32(-1) }
                return renamex_np(from, to, UInt32(RENAME_EXCL))
            }
        }
        guard result != 0 else { return }

        let error = posixError()
        if error.code == .EEXIST { throw CleanupError.destinationOccupied }
        guard error.code == .ENOTSUP || error.code == .EINVAL else { throw error }

        // Some SMB/NFS clients do not implement RENAME_EXCL. FileManager
        // rejects existing destinations. Its cross-volume copy path is avoided
        // by rechecking that both parents are on the same mounted volume.
        let sourceVolume = try MountedVolume.read(source.deletingLastPathComponent())
        let targetVolume = try MountedVolume.read(destination.deletingLastPathComponent())
        guard sourceVolume == targetVolume else { throw CleanupError.volumeChanged }
        try FileManager.default.moveItem(at: source, to: destination)
    }
}

struct MountedVolume: Codable, Equatable, Sendable {
    let root: URL
    let source: String
    let fileSystem: String
    let isLocal: Bool
    let volumeUUID: String?

    func matchesStorage(_ other: Self) -> Bool {
        if isLocal, other.isLocal, root == other.root,
           let volumeUUID, let otherUUID = other.volumeUUID {
            return volumeUUID == otherUUID
        }
        return self == other
    }

    static func read(_ url: URL) throws -> Self {
        var information = statfs()
        let result = url.withUnsafeFileSystemRepresentation { path in
            guard let path else { errno = EINVAL; return Int32(-1) }
            return statfs(path, &information)
        }
        guard result == 0 else { throw posixError() }

        func string<T>(_ value: T) -> String {
            withUnsafeBytes(of: value) { String(decoding: $0.prefix { $0 != 0 }, as: UTF8.self) }
        }

        let location = string(information.f_mntonname)
        let root = URL(filePath: location, directoryHint: .isDirectory).resolvingSymlinksInPath()
        let isLocal = information.f_flags & UInt32(MNT_LOCAL) != 0
        let uuid = isLocal ? try? url.resourceValues(forKeys: [.volumeUUIDStringKey]).volumeUUIDString : nil
        return Self(
            root: root,
            source: string(information.f_mntfromname),
            fileSystem: string(information.f_fstypename),
            isLocal: isLocal,
            volumeUUID: uuid
        )
    }
}

enum CleanupError: LocalizedError {
    case stalePhoto
    case keeperMissing
    case companionFile
    case changedDirectory
    case volumeChanged
    case recycleUnavailable
    case differentRecycleShare
    case alreadyInRecycle
    case destinationOccupied
    case trashLocationMissing
    case storedFileMissing

    var errorDescription: String? {
        switch self {
        case .stalePhoto: "Dosya değişmiş veya başka bir dosyayla değiştirilmiş. Yeniden tarayın."
        case .keeperMissing: "Grupta korunacak doğrulanmış bir kopya kalmadı. Yeniden tarayın."
        case .companionFile: "Yanında aynı adlı fotoğraf, video veya yan dosya var. Bu dosyalar birlikte incelenmeli."
        case .changedDirectory: "Klasör taşınmış veya başka bir konuma yönlendirilmiş."
        case .volumeChanged: "Özgün disk veya ağ paylaşımı erişilebilir değil."
        case .recycleUnavailable: "Paylaşımın çöp klasörüne erişilemedi. Mevcut bir çöp klasörü seçin veya ayırma klasörünü kullanın."
        case .differentRecycleShare: "Seçilen çöp klasörü bu dosyayla aynı ağ paylaşımında değil."
        case .alreadyInRecycle: "Dosya zaten seçilen çöp klasörünün içinde."
        case .destinationOccupied: "Özgün konumda aynı adlı bir öğe var. Yer açtıktan sonra geri almayı yeniden deneyin."
        case .trashLocationMissing: "macOS Çöp Sepeti konumu kaydedilemedi. Finder’da Çöp Sepeti’ni kontrol edin."
        case .storedFileMissing: "Taşınan dosya kayıtlı hedefte bulunamadı. Çöp kutusunu veya ayırma klasörünü kontrol edin."
        }
    }
}

func exists(_ url: URL) throws -> Bool {
    var information = stat()
    let result = url.withUnsafeFileSystemRepresentation { path in
        guard let path else { errno = EINVAL; return Int32(-1) }
        return lstat(path, &information)
    }
    if result == 0 { return true }
    let error = posixError()
    if error.code == .ENOENT { return false }
    throw error
}
