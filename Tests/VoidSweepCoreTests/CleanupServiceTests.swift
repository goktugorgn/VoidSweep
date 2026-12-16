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
    let report = try ExactDuplicateScanner().scan(roots: [photos])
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
    #expect(try ExactDuplicateScanner().scan(roots: [share, recycle]).mediaCount == 1)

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
    let report = try ExactDuplicateScanner().scan(roots: [photos])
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
    #expect(try ExactDuplicateScanner().scan(roots: [photos, holding]).mediaCount == 1)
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
    let report = try ExactDuplicateScanner().scan(roots: [share], excludingRecycleFolder: recycle)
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
    let report = try ExactDuplicateScanner().scan(roots: [photos])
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
    let report = try ExactDuplicateScanner().scan(roots: [photos])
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
    let report = try ExactDuplicateScanner().scan(roots: [root])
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
    let report = try ExactDuplicateScanner().scan(roots: [photos])
    var index = try PhotoSimilarityIndex(report: report)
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
