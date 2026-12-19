import Foundation

public struct CleanupResult: Sendable {
    public let batchID: UUID
    public private(set) var completed: Set<URL> = []
    public private(set) var issues: [ScanIssue] = []
    private(set) var restoredSnapshots: [URL: FileSnapshot] = [:]

    mutating func completed(_ url: URL, restoredSnapshot: FileSnapshot? = nil) {
        completed.insert(url)
        restoredSnapshots[url] = restoredSnapshot
    }

    mutating func record(_ url: URL, _ error: Error) {
        issues.append(ScanIssue(url: url, message: error.localizedDescription))
    }
}

public actor CleanupService {
    private let journal: CleanupJournal
    private let volumeAt: @Sendable (URL) throws -> MountedVolume
    private let trash: @Sendable (URL) throws -> URL?

    public init() {
        self.init(
            journalDirectory: URL.applicationSupportDirectory
                .appending(path: "VoidSweep/Undo", directoryHint: .isDirectory),
            volumeAt: MountedVolume.read,
            trash: Self.systemTrash
        )
    }

    init(
        journalDirectory: URL,
        volumeAt: @escaping @Sendable (URL) throws -> MountedVolume,
        trash: @escaping @Sendable (URL) throws -> URL?
    ) {
        journal = CleanupJournal(directory: journalDirectory)
        self.volumeAt = volumeAt
        self.trash = trash
    }

    public func history() throws -> [CleanupBatch] {
        try historyReport().batches
    }

    public func historyReport() throws -> (batches: [CleanupBatch], unreadable: Int) {
        try journal.withLock {
            let records = try journal.entries()
            let batches = Dictionary(grouping: records.valid, by: \.batchID)
            let history = batches.compactMap { id, entries -> CleanupBatch? in
                guard let date = entries.first?.date else { return nil }
                return CleanupBatch(id: id, date: date, remainingCount: entries.count)
            }
            .sorted { $0.date > $1.date }
            return (history, records.unreadable)
        }
    }

    public func moveMarked(
        _ marked: Set<URL>, in groups: [DuplicateGroup], nasDestination: NASCleanupDestination,
        recycleFolder: URL? = nil
    ) throws -> CleanupResult {
        try process(marked, in: groups, action: .move(nasDestination), recycleFolder: recycleFolder)
    }

    public func deleteMarkedPermanently(
        _ marked: Set<URL>, in groups: [DuplicateGroup], recycleFolder: URL? = nil
    ) throws -> CleanupResult {
        try process(marked, in: groups, action: .deletePermanently, recycleFolder: recycleFolder)
    }

    private enum Action {
        case move(NASCleanupDestination)
        case deletePermanently
    }

    private func process(
        _ marked: Set<URL>, in groups: [DuplicateGroup], action: Action, recycleFolder: URL?
    ) throws -> CleanupResult {
        try journal.withLock {
            let batchID = UUID()
            let date = Date()
            var result = CleanupResult(batchID: batchID)
            var directoryNames: [URL: Set<String>] = [:]

            for group in groups {
                let moving = group.files.filter { marked.contains($0.id) }
                guard !moving.isEmpty else { continue }
                let keepers = group.files.filter {
                    !marked.contains($0.id) && !CleanupLocations.contains($0.url, in: recycleFolder)
                }

                for photo in moving {
                    do {
                        guard !CleanupLocations.contains(photo.url, in: recycleFolder) else {
                            throw CleanupError.alreadyInRecycle
                        }
                        guard keepers.contains(where: isCurrent) else { throw CleanupError.keeperMissing }
                        guard isCurrent(photo) else { throw CleanupError.stalePhoto }
                        try verifyCompanions(of: photo, cache: &directoryNames)
                        switch action {
                        case .move(let destination):
                            try move(
                                photo, keepers: keepers, batchID: batchID, date: date, nasDestination: destination,
                                recycleFolder: recycleFolder, result: &result
                            )
                        case .deletePermanently:
                            // A second path to the same inode may just be an alias.
                            guard keepers.contains(where: {
                                ($0.snapshot.device != photo.snapshot.device || $0.snapshot.inode != photo.snapshot.inode)
                                    && isCurrent($0)
                            }) else { throw CleanupError.keeperMissing }
                            try photo.snapshot.deleteFile(at: photo.url)
                            result.completed(photo.url)
                        }
                    } catch {
                        result.record(photo.url, error)
                    }
                }
            }
            return result
        }
    }

    public func undo(batchID: UUID) throws -> CleanupResult {
        try journal.withLock {
            var result = CleanupResult(batchID: batchID)
            for entry in try journal.entries().valid where entry.batchID == batchID {
                do {
                    try restore(entry, result: &result)
                } catch {
                    result.record(entry.original, error)
                }
            }
            return result
        }
    }

    private func move(
        _ photo: MediaFile, keepers: [MediaFile], batchID: UUID, date: Date,
        nasDestination: NASCleanupDestination, recycleFolder: URL?, result: inout CleanupResult
    ) throws {
        let volume = try volumeAt(photo.url.deletingLastPathComponent())
        let id = UUID()
        let destination = volume.isLocal ? nil : try networkDestination(
            photo: photo, volume: volume, mode: nasDestination, recycleFolder: recycleFolder, id: id
        )
        var entry = CleanupEntry(
            id: id, batchID: batchID, date: date, original: photo.url,
            volume: volume, snapshot: photo.snapshot, destination: destination
        )

        try journal.save(entry)
        var createdDirectory: URL?
        do {
            if let destination {
                let directory = destination.deletingLastPathComponent()
                try FileManager.default.createDirectory(
                    at: directory, withIntermediateDirectories: false, attributes: [.posixPermissions: 0o700]
                )
                createdDirectory = directory
                try CleanupLocations.verifyDirectory(directory)
                guard try volumeAt(directory) == volume else { throw CleanupError.volumeChanged }
            }
            // Creating the journal and NAS directories can take time.
            guard keepers.contains(where: isCurrent) else { throw CleanupError.keeperMissing }
            guard isCurrent(photo) else { throw CleanupError.stalePhoto }
            if let destination {
                try CleanupLocations.move(photo.url, to: destination)
            } else {
                entry.destination = try trash(photo.url)
            }
            result.completed(photo.url)
        } catch {
            // Leave records whose state is uncertain, for example if a server
            // accepted a rename and the connection dropped before replying.
            if isCurrent(photo), try entry.destination.map({ try !exists($0) }) ?? true {
                try journal.remove(entry)
                if let createdDirectory { removeEmptyDirectory(createdDirectory) }
            }
            throw error
        }

        if volume.isLocal {
            guard let destination = entry.destination else { throw CleanupError.trashLocationMissing }
            try journal.save(entry)
            entry.trashBookmark = try? destination.bookmarkData()
            if entry.trashBookmark != nil { try? journal.save(entry) }
        }
    }

    private func restore(_ entry: CleanupEntry, result: inout CleanupResult) throws {
        let parent = entry.original.deletingLastPathComponent()
        try CleanupLocations.verifyDirectory(parent)
        guard try entry.volume.matchesStorage(volumeAt(parent)) else { throw CleanupError.volumeChanged }

        guard let storedDestination = entry.destination else {
            if try matches(entry.original, entry: entry) {
                try journal.remove(entry)
                return
            }
            throw CleanupError.trashLocationMissing
        }

        var destination = storedDestination
        if let bookmark = entry.trashBookmark {
            var stale = false
            if let resolved = try? URL(
                resolvingBookmarkData: bookmark, options: [.withoutUI, .withoutMounting],
                relativeTo: nil, bookmarkDataIsStale: &stale
            ), resolved.path(percentEncoded: false) == storedDestination.path(percentEncoded: false) {
                destination = resolved
            }
        }
        if try exists(entry.original) {
            guard try !exists(destination), try matches(entry.original, entry: entry) else {
                throw CleanupError.destinationOccupied
            }
        } else {
            let destinationParent = destination.deletingLastPathComponent().resolvingSymlinksInPath()
            guard destinationParent.path(percentEncoded: false)
                    == destination.deletingLastPathComponent().path(percentEncoded: false),
                  try entry.volume.matchesStorage(volumeAt(destinationParent)) else {
                throw CleanupError.volumeChanged
            }
            guard try exists(destination) else { throw CleanupError.storedFileMissing }
            guard try matches(destination, entry: entry) else { throw CleanupError.stalePhoto }

            try CleanupLocations.move(destination, to: entry.original)
        }
        let restored = try FileSnapshot(url: entry.original)
        guard entry.snapshot.matchesAfterMove(restored) else { throw CleanupError.stalePhoto }
        result.completed(entry.original, restoredSnapshot: restored)
        try journal.remove(entry)
        if !entry.volume.isLocal, storedDestination.deletingLastPathComponent().lastPathComponent == entry.id.uuidString {
            // A recovery batch may leave an empty per-item directory after undo.
            // Remove only that directory, and only if it is still empty.
            removeEmptyDirectory(storedDestination.deletingLastPathComponent())
        }
    }

    private func networkDestination(
        photo: MediaFile, volume: MountedVolume, mode: NASCleanupDestination,
        recycleFolder: URL?, id: UUID
    ) throws -> URL {
        let manager = FileManager.default
        let base: URL
        switch mode {
        case .shareRecycle:
            let recycle = recycleFolder
                ?? volume.root.appending(path: CleanupLocations.recycleName, directoryHint: .isDirectory)
            do {
                try CleanupLocations.verifyDirectory(recycle)
            } catch {
                throw CleanupError.recycleUnavailable
            }
            guard try volumeAt(recycle) == volume else { throw CleanupError.differentRecycleShare }
            let subdirectory = recycleFolder == nil ? "VoidSweep" : CleanupLocations.customRecycleSubdirectory
            base = recycle.appending(path: subdirectory, directoryHint: .isDirectory)
        case .holdingFolder:
            let scannedVolume = try volumeAt(photo.scanRoot)
            let root = scannedVolume == volume ? photo.scanRoot : volume.root
            base = root.appending(path: CleanupLocations.holdingName, directoryHint: .isDirectory)
        }

        if try !exists(base) {
            try manager.createDirectory(at: base, withIntermediateDirectories: false)
        }
        try CleanupLocations.verifyDirectory(base)
        guard try volumeAt(base) == volume else { throw CleanupError.volumeChanged }

        let itemDirectory = base.appending(path: id.uuidString, directoryHint: .isDirectory)
        return itemDirectory.appending(path: photo.name, directoryHint: .notDirectory)
    }

    private func removeEmptyDirectory(_ url: URL) {
        _ = url.withUnsafeFileSystemRepresentation { path in path.map { rmdir($0) } }
    }

    private func isCurrent(_ photo: MediaFile) -> Bool {
        // The scan stores a canonical path and the identity it actually read.
        let parent = photo.url.deletingLastPathComponent()
        return (try? CleanupLocations.verifyDirectory(parent)) != nil
            && (try? FileSnapshot(url: photo.url)) == photo.snapshot
    }

    private func matches(_ url: URL, entry: CleanupEntry) throws -> Bool {
        guard try exists(url) else { return false }
        let snapshot = try FileSnapshot(url: url)
        return entry.snapshot.matchesAfterMove(snapshot)
    }

    private func verifyCompanions(of file: MediaFile, cache: inout [URL: Set<String>]) throws {
        let folder = file.url.deletingLastPathComponent()
        if cache[folder] == nil {
            let names = try FileManager.default.contentsOfDirectory(atPath: folder.path(percentEncoded: false))
            cache[folder] = Set(names.map { $0.precomposedStringWithCanonicalMapping.lowercased() })
        }
        guard let names = cache[folder] else { return }
        let stem = file.url.deletingPathExtension().lastPathComponent.precomposedStringWithCanonicalMapping.lowercased()
        let fullName = file.name.precomposedStringWithCanonicalMapping.lowercased()
        let companionExtensions = file.kind == .photo
            ? ["xmp", "aae", "mov", "mp4", "m4v"]
            : ["xmp", "aae", "heic", "heif", "hif", "jpeg", "jpg", "png"]
        if companionExtensions.contains(where: { names.contains("\(stem).\($0)") || names.contains("\(fullName).\($0)") }) {
            throw CleanupError.companionFile
        }
    }

    private static func systemTrash(_ url: URL) throws -> URL? {
        var destination: NSURL?
        try FileManager.default.trashItem(at: url, resultingItemURL: &destination)
        return (destination as URL?)?.resolvingSymlinksInPath()
    }
}
