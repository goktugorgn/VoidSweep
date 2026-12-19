import Foundation
import Testing
import UniformTypeIdentifiers
@testable import VoidSweepCore

@Test func usesShareRecycleAndCanRetryUndoAfterAnOccupiedPath() async throws {
    let fixture = try ScanFixture()
    defer { fixture.cleanUp() }
    let photos = try fixture.directory("share/Photos")
    let recycle = try fixture.directory("share/#recycle")
    let keeper = try fixture.write("share/Photos/a.png", bytes: Data([1, 2, 3]))
    let selected = try fixture.write("share/Photos/b.png", bytes: Data([1, 2, 3]))
    let report = try await ExactDuplicateScanner().scan(roots: [photos])
    let share = photos.deletingLastPathComponent()
    let service = networkService(fixture, share: share)

    let move = try await service.moveMarked([selected], in: report.groups, nasDestination: .shareRecycle)
    #expect(move.completed == [selected])
    #expect(move.issues.isEmpty)
    #expect(try exists(keeper))
    #expect(try !exists(selected))
    #expect(!(try exists(photos.appending(path: CleanupLocations.holdingName))))
    let stored = try #require(try storedPhotos(in: recycle).first)
    #expect(try Data(contentsOf: stored) == Data([1, 2, 3]))
    #expect(try await ExactDuplicateScanner().scan(roots: [share, recycle]).mediaCount == 1)

    // A new instance reads the persistent record and must never overwrite the replacement.
    let restarted = networkService(fixture, share: share)
    let batch = try #require(try await restarted.history().first)
    try Data([7]).write(to: selected)
    let blocked = try await restarted.undo(batchID: batch.id)
    #expect(blocked.completed.isEmpty)
    #expect(blocked.issues.count == 1)
    #expect(try Data(contentsOf: selected) == Data([7]))
    #expect(try exists(stored))
    #expect(try await restarted.history().count == 1)

    try FileManager.default.removeItem(at: selected)
    let undo = try await restarted.undo(batchID: batch.id)
    #expect(undo.completed == [selected])
    #expect(undo.issues.isEmpty)
    #expect(try Data(contentsOf: selected) == Data([1, 2, 3]))
    #expect(try !exists(stored))
    #expect(try await restarted.history().isEmpty)
}

@Test func missingShareRecycleLeavesFilesAndOptionalHoldingFolderRemainsAvailable() async throws {
    let fixture = try ScanFixture()
    defer { fixture.cleanUp() }
    let photos = try fixture.directory("share/Photos")
    let share = photos.deletingLastPathComponent()
    try fixture.write("share/Photos/a.jpg", bytes: Data([2, 3]))
    let selected = try fixture.write("share/Photos/b.jpg", bytes: Data([2, 3]))
    let report = try await ExactDuplicateScanner().scan(roots: [photos])
    let service = networkService(fixture, share: share)

    let blocked = try await service.moveMarked([selected], in: report.groups, nasDestination: .shareRecycle)
    #expect(blocked.completed.isEmpty)
    #expect(blocked.issues.count == 1)
    #expect(try exists(selected))
    #expect(try !exists(share.appending(path: "#recycle")))

    let move = try await service.moveMarked([selected], in: report.groups, nasDestination: .holdingFolder)
    let holding = photos.appending(path: CleanupLocations.holdingName)
    #expect(move.completed == [selected])
    #expect(try storedPhotos(in: holding).count == 1)
    #expect(try await ExactDuplicateScanner().scan(roots: [photos, holding]).mediaCount == 1)
    let batch = try #require(try await service.history().first)
    #expect(try await service.undo(batchID: batch.id).completed == [selected])
    #expect(try exists(selected))
}

@Test func customRecycleFolderWorksOnTheSameShareAndRejectsAnotherShare() async throws {
    let fixture = try ScanFixture()
    defer { fixture.cleanUp() }
    let photos = try fixture.directory("share/Photos")
    let recycle = try fixture.directory("share/Network Trash")
    let otherShare = try fixture.directory("other-share")
    let otherRecycle = try fixture.directory("other-share/Network Trash")
    let share = photos.deletingLastPathComponent()
    let keeper = try fixture.write("share/Photos/keeper.png", bytes: Data([2, 3]))
    let selected = try fixture.write("share/Photos/selected.png", bytes: Data([2, 3]))
    try fixture.write("share/Network Trash/previously-removed.png", bytes: Data([2, 3]))
    let report = try await ExactDuplicateScanner().scan(roots: [share], excludingRecycleFolder: recycle)
    let service = CleanupService(
        journalDirectory: fixture.root.appending(path: "journal", directoryHint: .isDirectory),
        volumeAt: { url in
            fixtureVolume(url.pathComponents.starts(with: otherShare.pathComponents) ? otherShare : share)
        },
        trash: { _ in nil }
    )
    #expect(report.groups.first?.files.count == 2)
    #expect(report.mediaCount == 2)

    let blocked = try await service.moveMarked(
        [selected], in: report.groups, nasDestination: .shareRecycle, recycleFolder: otherRecycle
    )
    #expect(blocked.completed.isEmpty)
    #expect(blocked.issues.count == 1)
    #expect(try exists(selected))
    #expect(try FileManager.default.contentsOfDirectory(atPath: otherRecycle.path).isEmpty)

    let moved = try await service.moveMarked(
        [selected], in: report.groups, nasDestination: .shareRecycle, recycleFolder: recycle
    )
    #expect(moved.completed == [selected])
    let stored = recycle.appending(path: CleanupLocations.customRecycleSubdirectory)
    #expect(try storedPhotos(in: stored).count == 1)
    #expect(try exists(keeper))
    let batch = try #require(try await service.history().first)
    #expect(try await service.undo(batchID: batch.id).completed == [selected])
    #expect(try Data(contentsOf: selected) == Data([2, 3]))
}

@Test func skipsChangedFilesAndSidecarsWhileMovingTheRestOfTheBatch() async throws {
    let fixture = try ScanFixture()
    defer { fixture.cleanUp() }
    let photos = try fixture.directory("share/Photos")
    let share = photos.deletingLastPathComponent()
    let keeper = try fixture.write("share/Photos/a.heic", bytes: Data([1, 2]))
    let candidate = try fixture.write("share/Photos/b.heic", bytes: Data([1, 2]))
    let changed = try fixture.write("share/Photos/c.heic", bytes: Data([1, 2]))
    let paired = try fixture.write("share/Photos/d.heic", bytes: Data([1, 2]))
    try fixture.write("share/Photos/D.MOV", bytes: Data([5]))
    let report = try await ExactDuplicateScanner().scan(roots: [photos])
    try Data([3, 4]).write(to: changed, options: [.atomic])
    let service = networkService(fixture, share: share)

    let outcome = try await service.moveMarked(
        [candidate, changed, paired], in: report.groups, nasDestination: .holdingFolder
    )

    #expect(outcome.completed == [candidate])
    #expect(Set(outcome.issues.map(\.url)) == [changed, paired])
    #expect(try exists(keeper))
    #expect(try Data(contentsOf: changed) == Data([3, 4]))
    #expect(try exists(paired))
    #expect(try await service.history().first?.remainingCount == 1)
}

@Test func aDisappearedKeeperPreventsMovingTheRemainingCopy() async throws {
    let fixture = try ScanFixture()
    defer { fixture.cleanUp() }
    let photos = try fixture.directory("share/Photos")
    let keeper = try fixture.write("share/Photos/a.jpeg", bytes: Data([8, 9]))
    let selected = try fixture.write("share/Photos/b.jpeg", bytes: Data([8, 9]))
    let report = try await ExactDuplicateScanner().scan(roots: [photos])
    try FileManager.default.removeItem(at: keeper)
    let service = networkService(fixture, share: photos.deletingLastPathComponent())

    let outcome = try await service.moveMarked([selected], in: report.groups, nasDestination: .holdingFolder)

    #expect(outcome.completed.isEmpty)
    #expect(outcome.issues.count == 1)
    #expect(try exists(selected))
    #expect(try await service.history().isEmpty)
}

@Test func aRecordedNetworkMoveCanBeUndoneAfterAnInterruptedBatch() async throws {
    let fixture = try ScanFixture()
    defer { fixture.cleanUp() }
    let photos = try fixture.directory("share/Photos")
    let holding = try fixture.directory("share/Photos/.VoidSweep-Quarantine/synthetic")
    let share = photos.deletingLastPathComponent()
    let original = try fixture.write("share/Photos/original.jpg", bytes: Data([1, 9]))
    let destination = holding.appending(path: original.lastPathComponent)
    let entry = CleanupEntry(
        id: UUID(), batchID: UUID(), date: .now, original: original,
        volume: fixtureVolume(share), snapshot: try FileSnapshot(url: original), destination: destination
    )
    let journal = CleanupJournal(directory: fixture.root.appending(path: "journal", directoryHint: .isDirectory))
    try journal.withLock { try journal.save(entry) }
    try CleanupLocations.move(original, to: destination)

    let restarted = networkService(fixture, share: share)
    let result = try await restarted.undo(batchID: entry.batchID)

    #expect(result.completed == [original])
    #expect(try Data(contentsOf: original) == Data([1, 9]))
    #expect(try await restarted.history().isEmpty)
}

private func fixtureVolume(_ share: URL) -> MountedVolume {
    MountedVolume(root: share, source: "fixture:/share", fileSystem: "smbfs", isLocal: false, volumeUUID: nil)
}

private func networkService(_ fixture: ScanFixture, share: URL) -> CleanupService {
    return CleanupService(
        journalDirectory: fixture.root.appending(path: "journal", directoryHint: .isDirectory),
        volumeAt: { _ in fixtureVolume(share) },
        trash: { url in
            Issue.record("Unexpected local Trash call for \(url.lastPathComponent)")
            return nil
        }
    )
}

private func storedPhotos(in folder: URL) throws -> [URL] {
    let entries = try #require(FileManager.default.enumerator(
        at: folder, includingPropertiesForKeys: nil
    ))
    return entries.compactMap { $0 as? URL }.filter {
        ["png", "jpg", "heic"].contains($0.pathExtension)
    }
}

@Test func movesStandaloneExactVideoCopiesAndKeepsPairedVideosInPlace() async throws {
    let fixture = try ScanFixture()
    defer { fixture.cleanUp() }
    let root = try fixture.directory("share/Media")
    let keeper = try fixture.write("share/Media/a.mov", bytes: Data([3, 9, 7]))
    let duplicate = try fixture.write("share/Media/b.MP4", bytes: Data([3, 9, 7]))
    let companion = try fixture.write("share/Media/live.MOV", bytes: Data([3, 9, 7]))
    try fixture.write("share/Media/LIVE.HEIC", bytes: Data([6]))
    try fixture.write("share/Media/audio.mp3", bytes: Data([3, 9, 7]))
    let report = try await ExactDuplicateScanner().scan(roots: [root])
    let group = try #require(report.groups.first)
    #expect(report.mediaCount == 4)
    #expect(report.groups.count == 1)
    #expect(group.files.allSatisfy { $0.kind == .video })
    #expect(Set(group.files.map(\.id)) == [keeper, duplicate, companion])

    let service = networkService(fixture, share: root.deletingLastPathComponent())
    let moved = try await service.moveMarked(
        [duplicate, companion], in: report.groups, nasDestination: .holdingFolder
    )
    #expect(moved.completed == [duplicate])
    #expect(moved.issues.map(\.url) == [companion])
    #expect(try exists(keeper))
    #expect(try exists(companion))
    let batch = try #require(try await service.history().first)
    #expect(try await service.undo(batchID: batch.id).completed == [duplicate])
}

@Test func aRestoredSimilarPhotoRegroupsFromTheCachedIndexAndCanBeMovedAgain() async throws {
    let fixture = try ScanFixture()
    defer { fixture.cleanUp() }
    let photos = try fixture.directory("share/Photos")
    let keeper = photos.appending(path: "original.png")
    let copy = photos.appending(path: "smaller.jpg")
    try writePhoto(keeper, width: 400, height: 300, variant: 0, type: .png)
    try writePhoto(copy, width: 240, height: 180, variant: 0, type: .jpeg)
    let report = try await ExactDuplicateScanner().scan(roots: [photos])
    var index = try await PhotoSimilarityIndex(report: report)
    let service = networkService(fixture, share: photos.deletingLastPathComponent())
    let groups = try index.results(from: report, threshold: 90).groups
    let moved = try await service.moveMarked([copy], in: groups, nasDestination: .holdingFolder)
    #expect(moved.completed == [copy])
    #expect(try index.results(from: report, threshold: 90, excluding: moved.completed).groups.isEmpty)
    let batch = try #require(try await service.history().first)
    let restored = try await service.undo(batchID: batch.id)
    #expect(restored.completed == [copy])

    index.refreshRestoredFiles(from: restored)
    let restoredGroups = try index.results(from: report, threshold: 90).groups
    #expect(try await service.moveMarked([copy], in: restoredGroups, nasDestination: .holdingFolder).completed == [copy])
    #expect(try exists(keeper))
}

@Test func invalidJournalFilesCannotHideOrRemoveAValidRecovery() async throws {
    let fixture = try ScanFixture()
    defer { fixture.cleanUp() }
    let photos = try fixture.directory("share/Photos")
    let original = try fixture.write("share/Photos/a.jpg", bytes: Data([1]))
    try fixture.write("share/Photos/b.jpg", bytes: Data([1]))
    let report = try await ExactDuplicateScanner().scan(roots: [photos])
    let service = networkService(fixture, share: photos.deletingLastPathComponent())
    _ = try await service.moveMarked([original], in: report.groups, nasDestination: .holdingFolder)
    let journal = try fixture.directory("journal")
    let valid = try #require(try FileManager.default.contentsOfDirectory(
        at: journal, includingPropertiesForKeys: nil
    ).first { $0.pathExtension == "json" })
    let corrupt = try fixture.write("journal/broken.json", bytes: Data("{".utf8))
    let wrongID = journal.appending(path: "\(UUID()).json")
    try FileManager.default.copyItem(at: valid, to: wrongID)
    let linked = journal.appending(path: "\(UUID()).json")
    try FileManager.default.createSymbolicLink(at: linked, withDestinationURL: valid)

    let history = try await service.historyReport()
    #expect(history.unreadable == 3)
    let batch = try #require(history.batches.first)
    #expect(batch.remainingCount == 1)
    let result = try await service.undo(batchID: batch.id)
    #expect(result.completed == [original])
    #expect(result.issues.isEmpty)
    #expect(try await service.history().isEmpty)
    #expect(try exists(corrupt))
    #expect(try exists(wrongID))
    #expect(try exists(linked))
}

@Test func undoOfOlderBatchCannotSubstituteAnotherFileIntoNewScan() async throws {
    let fixture = try ScanFixture()
    defer { fixture.cleanUp() }
    let photos = try fixture.directory("share/Photos")
    let original = try fixture.write("share/Photos/a.jpg", bytes: Data([1]))
    try fixture.write("share/Photos/b.jpg", bytes: Data([1]))
    let service = networkService(fixture, share: photos.deletingLastPathComponent())
    let scanner = ExactDuplicateScanner()
    let first = try await scanner.scan(roots: [photos])
    _ = try await service.moveMarked([original], in: first.groups, nasDestination: .holdingFolder)
    let previous = try #require(try await service.history().first)
    try fixture.write("share/Photos/a.jpg", bytes: Data([2]))
    let onlyCopy = try fixture.write("share/Photos/c.jpg", bytes: Data([2]))
    let second = try await scanner.scan(roots: [photos])
    _ = try await service.moveMarked([original], in: second.groups, nasDestination: .holdingFolder)
    let undo = try await service.undo(batchID: previous.id)
    #expect(try Data(contentsOf: original) == Data([1]))
    let attempt = try await service.moveMarked(
        [onlyCopy], in: second.refreshingFiles(from: undo).groups, nasDestination: .holdingFolder
    )
    #expect(attempt.completed.isEmpty)
    #expect(attempt.issues.map(\.url) == [onlyCopy])
    #expect(try exists(onlyCopy))
}

@Test func keeperIsRecheckedAfterPreparingTheDestination() async throws {
    let fixture = try ScanFixture()
    defer { fixture.cleanUp() }
    let photos = try fixture.directory("share/Photos")
    let share = photos.deletingLastPathComponent()
    let keeper = try fixture.write("share/Photos/a.jpg", bytes: Data([3]))
    let selected = try fixture.write("share/Photos/b.jpg", bytes: Data([3]))
    let report = try await ExactDuplicateScanner().scan(roots: [photos])
    let service = CleanupService(
        journalDirectory: fixture.root.appending(path: "journal", directoryHint: .isDirectory),
        volumeAt: { folder in
            if folder.lastPathComponent == CleanupLocations.holdingName {
                try Data([4]).write(to: keeper, options: .atomic)
            }
            return fixtureVolume(share)
        }, trash: { _ in nil }
    )
    let moved = try await service.moveMarked([selected], in: report.groups, nasDestination: .holdingFolder)
    #expect(moved.completed.isEmpty)
    #expect(moved.issues.map(\.url) == [selected])
    #expect(try exists(selected))
    #expect(try await service.history().isEmpty)
}

@Test func cleanupRejectsAllMarkedGroupEvenWithoutReviewModel() async throws {
    let fixture = try ScanFixture()
    defer { fixture.cleanUp() }
    let photos = try fixture.directory("share/Photos")
    let a = try fixture.write("share/Photos/a.jpg", bytes: Data([1]))
    let b = try fixture.write("share/Photos/b.jpg", bytes: Data([1]))
    let report = try await ExactDuplicateScanner().scan(roots: [photos])
    let service = networkService(fixture, share: photos.deletingLastPathComponent())
    let result = try await service.moveMarked([a, b], in: report.groups, nasDestination: .holdingFolder)
    #expect(result.completed.isEmpty)
    #expect(Set(result.issues.map(\.url)) == [a, b])
    #expect(try exists(a))
    #expect(try exists(b))
    #expect(try await service.history().isEmpty)
}

@Test func undoRejectsDifferentMountAndRetriesOnOriginalShare() async throws {
    let fixture = try ScanFixture()
    defer { fixture.cleanUp() }
    let photos = try fixture.directory("share/Photos")
    let share = photos.deletingLastPathComponent()
    let original = try fixture.write("share/Photos/a.jpg", bytes: Data([1]))
    try fixture.write("share/Photos/b.jpg", bytes: Data([1]))
    let report = try await ExactDuplicateScanner().scan(roots: [photos])
    let service = networkService(fixture, share: share)
    let move = try await service.moveMarked([original], in: report.groups, nasDestination: .holdingFolder)
    let other = CleanupService(
        journalDirectory: fixture.root.appending(path: "journal", directoryHint: .isDirectory),
        volumeAt: { _ in
            MountedVolume(root: share, source: "other:/share", fileSystem: "smbfs", isLocal: false, volumeUUID: nil)
        }, trash: { _ in nil }
    )
    let blocked = try await other.undo(batchID: move.batchID)
    #expect(blocked.issues.map(\.url) == [original])
    #expect(try !exists(original))
    #expect(try await other.history().count == 1)
    #expect(try await service.undo(batchID: move.batchID).completed == [original])
}

@Test func undoOfMultipleFilesKeepsMissingAndChangedDestinationsPending() async throws {
    let fixture = try ScanFixture()
    defer { fixture.cleanUp() }
    let photos = try fixture.directory("share/Photos")
    let share = photos.deletingLastPathComponent()
    let a = try fixture.write("share/Photos/a.jpg", bytes: Data([1]))
    let b = try fixture.write("share/Photos/b.jpg", bytes: Data([1]))
    let c = try fixture.write("share/Photos/c.jpg", bytes: Data([1]))
    try fixture.write("share/Photos/d.jpg", bytes: Data([1]))
    let report = try await ExactDuplicateScanner().scan(roots: [photos])
    let service = networkService(fixture, share: share)
    let move = try await service.moveMarked([a,b,c], in: report.groups, nasDestination: .holdingFolder)
    let files = try storedPhotos(in: photos.appending(path: CleanupLocations.holdingName))
    let first = try #require(files.first { $0.lastPathComponent == "a.jpg" })
    let second = try #require(files.first { $0.lastPathComponent == "b.jpg" })
    try FileManager.default.removeItem(at: first)
    try Data([2]).write(to: second, options: .atomic)
    let undo = try await service.undo(batchID: move.batchID)
    #expect(undo.completed == [c])
    #expect(Set(undo.issues.map(\.url)) == [a,b])
    #expect(try await service.history().first?.remainingCount == 2)
    #expect(try Data(contentsOf: second) == Data([2]))
    #expect(try !exists(a))
    #expect(try !exists(b))
}

@Test func symlinkedHoldingFolderIsNeverUsed() async throws {
    let fixture = try ScanFixture()
    defer { fixture.cleanUp() }
    let photos = try fixture.directory("share/Photos")
    let other = try fixture.directory("elsewhere")
    let selected = try fixture.write("share/Photos/a.png", bytes: Data([1]))
    try fixture.write("share/Photos/b.png", bytes: Data([1]))
    let report = try await ExactDuplicateScanner().scan(roots: [photos])
    try FileManager.default.createSymbolicLink(
        at: photos.appending(path: CleanupLocations.holdingName), withDestinationURL: other
    )
    let service = networkService(fixture, share: photos.deletingLastPathComponent())
    let result = try await service.moveMarked([selected], in: report.groups, nasDestination: .holdingFolder)
    #expect(result.issues.map(\.url) == [selected])
    #expect(try exists(selected))
    #expect(try FileManager.default.contentsOfDirectory(atPath: other.path).isEmpty)
}

@Test func failedTrashCallLeavesSourceAndNoPhantomJournalRecord() async throws {
    let fixture = try ScanFixture()
    defer { fixture.cleanUp() }
    let photos = try fixture.directory("photos")
    let chosen = try fixture.write("photos/a.mov", bytes: Data([1]))
    try fixture.write("photos/b.mov", bytes: Data([1]))
    let report = try await ExactDuplicateScanner().scan(roots: [photos])
    let service = CleanupService(
        journalDirectory: fixture.root.appending(path: "journal", directoryHint: .isDirectory),
        volumeAt: MountedVolume.read,
        trash: { _ in throw CocoaError(.fileWriteNoPermission) }
    )
    let result = try await service.moveMarked([chosen], in: report.groups, nasDestination: .shareRecycle)
    #expect(result.completed.isEmpty)
    #expect(result.issues.map(\.url) == [chosen])
    #expect(try exists(chosen))
    #expect(try await service.history().isEmpty)
}

@Test func permanentDeletionSkipsSidecarsReplacementsAndUnmarkedFiles() async throws {
    let fixture = try ScanFixture()
    defer { fixture.cleanUp() }
    let photos = try fixture.directory("share/Photos")
    let keeper = try fixture.write("share/Photos/a.jpg", bytes: Data([1]))
    let selected = try fixture.write("share/Photos/b.jpg", bytes: Data([1]))
    let paired = try fixture.write("share/Photos/c.jpg", bytes: Data([1]))
    let replaced = try fixture.write("share/Photos/d.jpg", bytes: Data([1]))
    let outsider = try fixture.write("outside.jpg", bytes: Data([1]))
    let report = try await ExactDuplicateScanner().scan(roots: [photos])
    try fixture.write("share/Photos/C.XMP", bytes: Data([5]))
    try Data([8]).write(to: replaced, options: .atomic)
    let service = networkService(fixture, share: photos.deletingLastPathComponent())
    let result = try await service.deleteMarkedPermanently(
        [selected, paired, replaced, outsider], in: report.groups
    )
    #expect(result.completed == [selected])
    #expect(Set(result.issues.map(\.url)) == [paired, replaced])
    #expect(try !exists(selected))
    #expect(try exists(keeper))
    #expect(try exists(paired))
    #expect(try exists(outsider))
    #expect(try Data(contentsOf: replaced) == Data([8]))
    #expect(try await service.history().isEmpty)
    #expect(try !exists(photos.appending(path: CleanupLocations.holdingName)))
}

@Test func permanentDeletionRequiresAnIndependentUnchangedKeeper() async throws {
    let fixture = try ScanFixture()
    defer { fixture.cleanUp() }
    let photos = try fixture.directory("photos")
    let keeper = try fixture.write("photos/a.jpg", bytes: Data([1]))
    let selected = try fixture.write("photos/b.jpg", bytes: Data([1]))
    let report = try await ExactDuplicateScanner().scan(roots: [photos])
    let service = networkService(fixture, share: fixture.root)
    let all = try await service.deleteMarkedPermanently([keeper, selected], in: report.groups)
    #expect(all.completed.isEmpty)
    #expect(all.issues.count == 2)
    try FileManager.default.removeItem(at: keeper)
    let missing = try await service.deleteMarkedPermanently([selected], in: report.groups)
    #expect(missing.completed.isEmpty)
    #expect(missing.issues.map(\.url) == [selected])
    try FileManager.default.linkItem(at: selected, to: keeper)
    let aliases = try await ExactDuplicateScanner().scan(roots: [photos])
    let linked = try await service.deleteMarkedPermanently([selected], in: aliases.groups)
    #expect(linked.issues.map(\.url) == [selected])
    #expect(try exists(selected))
}

@Test func permanentDeletionCannotRemoveASubstitutedDirectoryOrSymbolicLink() throws {
    let fixture = try ScanFixture()
    defer { fixture.cleanUp() }
    let original = try fixture.write("photo.jpg", bytes: Data([1]))
    let snapshot = try FileSnapshot(url: original)
    try FileManager.default.removeItem(at: original)
    _ = try fixture.directory("photo.jpg")
    let child = try fixture.write("photo.jpg/child.jpg", bytes: Data([2]))
    #expect(throws: (any Error).self) { try snapshot.deleteFile(at: original) }
    #expect(try exists(child))
    let link = fixture.root.appending(path: "link.jpg")
    try FileManager.default.createSymbolicLink(at: link, withDestinationURL: child)
    #expect(throws: (any Error).self) { try snapshot.deleteFile(at: link) }
    #expect(try exists(link))
    #expect(try exists(child))
}
