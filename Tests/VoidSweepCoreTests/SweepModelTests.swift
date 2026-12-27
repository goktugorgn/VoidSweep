import Foundation
import Testing
@testable import VoidSweep
@testable import VoidSweepCore

@MainActor
private func waitForIdle(_ model: SweepModel) async throws {
    let deadline = ContinuousClock.now + .seconds(10)
    while model.isBusy {
        try #require(ContinuousClock.now < deadline, "Timed out waiting for SweepModel")
        try await Task.sleep(for: .milliseconds(10))
    }
}

@MainActor
@Test func reviewSelectionAutomaticUndoAndRapidThresholdChangesStaySeparate() async throws {
    let fixture = try ScanFixture()
    defer { fixture.cleanUp() }
    let first = fixture.root.appending(path: "first.png")
    let second = fixture.root.appending(path: "second.png")
    let small = fixture.root.appending(path: "small.jpg")
    try writePhoto(first, width: 640, height: 480, variant: 0, type: .png)
    try FileManager.default.copyItem(at: first, to: second)
    try writePhoto(small, width: 240, height: 180, variant: 0, type: .jpeg)
    let model = SweepModel(defaults: try #require(UserDefaults(suiteName: UUID().uuidString)))
    #expect(model.similarityThreshold == 90)
    model.addSources([fixture.root, fixture.root])
    #expect(model.sources.count == 1)
    model.startScan()
    #expect(model.isScanning)
    model.setSimilarityThreshold(10)
    #expect(model.similarityThreshold == 90)
    try await waitForIdle(model)
    #expect(model.report?.groups.first?.files.count == 3)
    model.selection = [small]
    #expect(model.focusedFile?.id == small)
    #expect(model.review.marked.isEmpty)
    model.markSelection()
    model.selection = [first]
    model.markAutomatically()
    #expect(model.review.marked.count == 2)
    #expect(model.canUndoAutomaticMarks)
    model.undoAutomaticMarks()
    #expect(model.review.marked == [small])
    #expect(model.selection == [first])
    model.markAutomatically()
    model.setSimilarityThreshold(75)
    #expect(model.review.marked.isEmpty)
    model.setSimilarityThreshold(10)
    model.setSimilarityThreshold(110)
    try await waitForIdle(model)
    #expect(model.similarityThreshold == 100)
    #expect(model.report?.groups.first?.match == .exact)
    #expect(model.report?.groups.first?.files.count == 2)
    #expect(!model.canMove)
    #expect(!model.canUndoAutomaticMarks)
    model.setSimilarityThreshold(0)
    try await waitForIdle(model)
    #expect(model.similarityThreshold == 10)
    #expect(model.report?.groups.first?.files.count == 3)
    model.preserve(first)
    #expect(model.review.marked == [second, small])
    model.removeSource(fixture.root)
    #expect(model.report == nil)
    #expect(model.review.marked.isEmpty)
    #expect(model.selection.isEmpty)
    #expect(!model.canStart)
}

@MainActor
@Test func cancelledScanCanRestartWithoutPublishingStaleResults() async throws {
    let fixture = try ScanFixture()
    defer { fixture.cleanUp() }
    try fixture.write("first.mov", bytes: Data([3]))
    try fixture.write("second.mov", bytes: Data([3]))
    let model = SweepModel(defaults: try #require(UserDefaults(suiteName: UUID().uuidString)))
    model.addSources([fixture.root])
    model.startScan()
    model.cancelScan()
    #expect(model.isCancelling)
    try await waitForIdle(model)
    #expect(model.report == nil)
    #expect(model.progress == nil)
    #expect(model.canStart)
    model.startScan()
    try await waitForIdle(model)
    #expect(model.report?.groups.count == 1)
    #expect(model.report?.groups.first?.match == .exact)
    #expect(model.status == nil)
}

@MainActor
@Test func onlyUndoFromCurrentScanReintroducesMovedPaths() async throws {
    let fixture = try ScanFixture()
    defer { fixture.cleanUp() }
    let photos = try fixture.directory("photos")
    let trash = try fixture.directory("trash")
    let suite = UUID().uuidString
    let defaults = try #require(UserDefaults(suiteName: suite))
    defer { defaults.removePersistentDomain(forName: suite) }
    let service = CleanupService(
        journalDirectory: fixture.root.appending(path: "journal", directoryHint: .isDirectory),
        volumeAt: MountedVolume.read,
        trash: { file in
            let destination = trash.appending(path: UUID().uuidString)
            try FileManager.default.moveItem(at: file, to: destination)
            return destination
        }
    )
    let model = SweepModel(cleanup: service, defaults: defaults)
    model.setRecycleFolder(trash)
    #expect(SweepModel(cleanup: service, defaults: defaults).recycleFolder == trash)
    model.setRecycleFolder(nil)
    #expect(defaults.string(forKey: "nasRecycleFolder") == nil)
    let path = try fixture.write("photos/a.mov", bytes: Data([1]))
    try fixture.write("photos/b.mov", bytes: Data([1]))
    model.addSources([photos])
    model.setSimilarityThreshold(100)
    model.startScan()
    try await waitForIdle(model)
    model.selection = [path]
    model.markSelection()
    model.moveMarked(to: .holdingFolder)
    try await waitForIdle(model)
    #expect(model.report?.groups.isEmpty == true)
    let old = try #require(model.history.first)
    try fixture.write("photos/a.mov", bytes: Data([2]))
    try fixture.write("photos/c.mov", bytes: Data([2]))
    model.startScan()
    try await waitForIdle(model)
    model.selection = [path]
    model.markSelection()
    model.moveMarked(to: .holdingFolder)
    try await waitForIdle(model)
    let recent = try #require(model.history.first { $0.id != old.id })
    model.undo(old)
    try await waitForIdle(model)
    try #require(model.cleanupIssues.isEmpty, "Undo failed \(model.cleanupIssues.map(\.message))")
    #expect(model.report?.groups.isEmpty == true)
    #expect(try Data(contentsOf: path) == Data([1]))
    model.undo(recent)
    try await waitForIdle(model)
    #expect(model.cleanupIssues.count == 1)
    #expect(model.history.count == 1)
    try FileManager.default.moveItem(at: path, to: fixture.root.appending(path: "saved.mov"))
    model.undo(recent)
    try await waitForIdle(model)
    #expect(model.report?.groups.first?.files.count == 2)
    #expect(model.history.isEmpty)
    #expect(try Data(contentsOf: path) == Data([2]))
}

@MainActor
@Test func restoringPreviousSourcesRequiresExplicitScanAndNeverRestoresMarks() async throws {
    let fixture = try ScanFixture()
    defer { fixture.cleanUp() }
    let suite = UUID().uuidString
    let defaults = try #require(UserDefaults(suiteName: suite))
    defer { defaults.removePersistentDomain(forName: suite) }
    let cache = fixture.root.appending(path: "index")
    let root = try fixture.directory("photos")
    try fixture.write("photos/a.jpg", bytes: Data([1]))
    try fixture.write("photos/b.jpg", bytes: Data([1]))
    let first = SweepModel(defaults: defaults, cacheDirectory: cache)
    first.addSources([root])
    first.setSimilarityThreshold(100)
    first.startScan()
    try await waitForIdle(first)
    first.markAutomatically()
    #expect(first.review.marked.count == 1)

    let second = SweepModel(defaults: defaults, cacheDirectory: cache)
    #expect(second.sources.isEmpty)
    second.restoreSources()
    #expect(second.sources == [root])
    #expect(second.similarityThreshold == 100)
    #expect(!second.isBusy)
    #expect(second.report == nil)
    second.startScan()
    try await waitForIdle(second)
    #expect(second.report?.reusedDigests == 2)
    #expect(second.review.marked.isEmpty)
    second.forgetSources()
    #expect(SweepModel(defaults: defaults, cacheDirectory: cache).previousSources.isEmpty)
}

@MainActor
@Test func draggingThresholdDoesNotRegroupClearMarksOrSaveUntilRelease() async throws {
    let fixture = try ScanFixture()
    defer { fixture.cleanUp() }
    let photos = try fixture.directory("photos")
    try fixture.write("photos/a.png", bytes: Data([1]))
    let selected = try fixture.write("photos/b.png", bytes: Data([1]))
    let suite = UUID().uuidString
    let defaults = try #require(UserDefaults(suiteName: suite))
    defer { defaults.removePersistentDomain(forName: suite) }
    let model = SweepModel(defaults: defaults, cacheDirectory: try fixture.directory("cache"))
    model.addSources([photos])
    model.setSimilarityThreshold(100)
    model.startScan()
    try await waitForIdle(model)
    model.selection = [selected]
    model.markSelection()
    for value in [95, 40, 90, 100] {
        model.previewThreshold(value)
        #expect(model.displayedThreshold == value)
        #expect(model.similarityThreshold == 100)
        #expect(!model.isRefining)
        #expect(model.review.marked == [selected])
        #expect(defaults.integer(forKey: "lastScanThreshold") == 100)
    }
    model.finishThresholdEdit()
    #expect(model.review.marked == [selected])
    model.previewThreshold(90)
    model.finishThresholdEdit()
    #expect(model.similarityThreshold == 90)
    #expect(model.isRefining)
    #expect(model.review.marked.isEmpty)
    #expect(defaults.integer(forKey: "lastScanThreshold") == 90)
    try await waitForIdle(model)
}

@MainActor
@Test func permanentDeleteUpdatesResultsWithoutCreatingAnUndoBatch() async throws {
    let fixture = try ScanFixture()
    defer { fixture.cleanUp() }
    let photos = try fixture.directory("photos")
    let keeper = try fixture.write("photos/a.jpg", bytes: Data([1]))
    let selected = try fixture.write("photos/b.jpg", bytes: Data([1]))
    let service = CleanupService(
        journalDirectory: try fixture.directory("journal"), volumeAt: MountedVolume.read,
        trash: { _ in Issue.record("Permanent delete must bypass Trash"); return nil }
    )
    let model = SweepModel(cleanup: service, defaults: try #require(UserDefaults(suiteName: UUID().uuidString)))
    model.addSources([photos])
    model.setSimilarityThreshold(100)
    model.startScan()
    try await waitForIdle(model)
    model.selection = [selected]
    #expect(model.deletionPlan() == nil)
    #expect(!model.isBusy)
    model.markSelection()
    let plan = try #require(model.deletionPlan())
    #expect(plan.exactCount == 1 && plan.similarCount == 0)
    model.deleteMarkedPermanently(plan, confirmation: "")
    #expect(model.cleanupActivity == .deleting)
    try await waitForIdle(model)
    #expect(model.history.isEmpty)
    #expect(model.cleanupIssues.isEmpty)
    #expect(model.report?.groups.isEmpty == true)
    #expect(model.review.marked.isEmpty)
    #expect(try exists(keeper))
    #expect(try !exists(selected))
    model.setSimilarityThreshold(90)
    try await waitForIdle(model)
    #expect(model.report?.groups.isEmpty == true)
}

@MainActor
@Test func similarityPresetsReplacePendingSliderValues() {
    let model = SweepModel()
    #expect(model.similarityThreshold == SimilarityPreset.standard.rawValue)
    #expect(SimilarityPreset.allCases.map(\.rawValue) == [100, 90, 88, 86])
    for preset in SimilarityPreset.allCases {
        model.previewThreshold(50)
        model.setSimilarityThreshold(preset.rawValue)
        model.finishThresholdEdit()
        #expect(model.displayedThreshold == preset.rawValue)
        #expect(model.similarityThreshold == preset.rawValue)
    }
}

@MainActor
@Test func automaticMotionMarksCanBeUndoneBeforeMoving() async throws {
    let fixture = try ScanFixture()
    defer { fixture.cleanUp() }
    let media = try fixture.directory("media")
    for ext in ["webp", "mp4"] {
        let source = try #require(Bundle.module.url(forResource: "Grays", withExtension: ext))
        try FileManager.default.copyItem(at: source, to: media.appending(path: "clip." + ext))
    }
    let model = SweepModel(defaults: try #require(UserDefaults(suiteName: UUID().uuidString)),
                           cacheDirectory: try fixture.directory("cache"))
    model.addSources([media])
    model.startScan()
    try await waitForIdle(model)
    let group = try #require(model.report?.groups.first)
    guard case .motion = group.match else { Issue.record("Expected motion group"); return }
    model.markAutomatically()
    #expect(model.review.marked.count == 1)
    #expect(model.review.isKeeper(group.files[0].id))
    #expect(model.canUndoAutomaticMarks)
    let plan = try #require(model.deletionPlan())
    #expect(plan.motionCount == 1 && plan.similarCount == 1)
    model.deleteMarkedPermanently(plan, confirmation: "")
    #expect(!model.isBusy)
    model.undoAutomaticMarks()
    #expect(model.review.marked.isEmpty)
    model.markAutomatically()
    model.setSimilarityThreshold(100)
    try await waitForIdle(model)
    #expect(model.review.marked.isEmpty)
    #expect(model.report?.groups.isEmpty == true)
    #expect(group.files.allSatisfy { FileManager.default.fileExists(atPath: $0.url.path) })
}

@MainActor
@Test func partialMoveUndoAndPermanentDeleteAreSeparateRounds() async throws {
    let fixture = try ScanFixture()
    defer { fixture.cleanUp() }
    let photos = try fixture.directory("photos")
    let trash = try fixture.directory("trash")
    let service = CleanupService(
        journalDirectory: try fixture.directory("journal"), volumeAt: MountedVolume.read,
        trash: { file in
            if file.lastPathComponent == "blocked.png" { throw CocoaError(.fileWriteNoPermission) }
            let destination = trash.appending(path: UUID().uuidString)
            try FileManager.default.moveItem(at: file, to: destination)
            return destination
        }
    )
    let model = SweepModel(cleanup: service, defaults: try #require(UserDefaults(suiteName: UUID().uuidString)))
    let original = photos.appending(path: "original.png")
    let copy = photos.appending(path: "copy.png")
    let blocked = photos.appending(path: "blocked.png")
    let small = photos.appending(path: "small.jpg")
    try writePhoto(original, width: 640, height: 480, variant: 0, type: .png)
    try FileManager.default.copyItem(at: original, to: copy)
    try FileManager.default.copyItem(at: original, to: blocked)
    try writePhoto(small, width: 240, height: 180, variant: 0, type: .jpeg)
    let copyBytes = try FileSnapshot(url: copy).byteCount
    let smallBytes = try FileSnapshot(url: small).byteCount
    model.addSources([photos])
    model.setSimilarityThreshold(100)
    model.startScan()
    try await waitForIdle(model)
    model.preserve(original)
    #expect(model.review.marked == [blocked, copy])
    model.moveMarked(to: .holdingFolder)
    model.moveMarked(to: .holdingFolder)
    try await waitForIdle(model)
    let batch = try #require(model.history.first)
    #expect(model.history.count == 1)
    #expect(model.completedBytes == copyBytes)
    #expect(model.cleanupIssues.map(\.url) == [blocked])
    #expect(model.review.marked.isEmpty && !model.canMove)
    #expect(model.deletionPlan() == nil)
    model.markAutomatically()
    #expect(model.review.marked.isEmpty)
    model.selection = [blocked]
    model.markSelection()
    model.moveMarked(to: .holdingFolder)
    try await waitForIdle(model)
    #expect(model.completedBytes == 0 && model.cleanupIssues.count == 1)
    #expect(!model.canMove && !model.canUndoAutomaticMarks)
    model.setSimilarityThreshold(90)
    try await waitForIdle(model)
    #expect(model.cleanupStatus == nil && model.cleanupIssues.isEmpty)
    model.markAutomatically()
    #expect(model.review.marked == [small])
    model.undo(batch)
    try await waitForIdle(model)
    #expect(model.history.isEmpty && model.review.marked.isEmpty)
    #expect(model.report?.groups.first?.files.count == 4)
    #expect(model.review.locked == [original])
    model.selection = [small]
    model.markSelection()
    #expect(model.cleanupStatus == nil)
    let plan = try #require(model.deletionPlan())
    #expect(plan.similarCount == 1 && plan.exactCount == 0 && plan.bytes == smallBytes)
    for invalid in ["", "  ", "silme"] {
        model.deleteMarkedPermanently(plan, confirmation: invalid)
        #expect(!model.isBusy)
        #expect(try exists(small))
    }
    model.deleteMarkedPermanently(plan, confirmation: "SİL")
    try await waitForIdle(model)
    #expect(model.completedBytes == smallBytes)
    #expect(try !exists(small))
    #expect(model.report?.groups.first?.files.count == 3)
    model.setSimilarityThreshold(100)
    #expect(model.cleanupStatus == nil && model.completedBytes == 0)
    #expect(!model.canMove)
    model.startScan()
    try await waitForIdle(model)
    #expect(model.review.marked.isEmpty && model.review.locked == [original])
    #expect(model.report?.groups.first?.files.count == 3)
    for url in [original, copy, blocked] { #expect(try exists(url)) }
}

@MainActor
@Test func locksSurviveRegroupingAndStaleDeletePlansCannotRun() async throws {
    let fixture = try ScanFixture()
    defer { fixture.cleanUp() }
    let root = try fixture.directory("media")
    let service = CleanupService(journalDirectory: try fixture.directory("journal"), volumeAt: MountedVolume.read,
                                 trash: { _ in Issue.record("Unexpected move"); return nil })
    let model = SweepModel(cleanup: service, defaults: try #require(UserDefaults(suiteName: UUID().uuidString)))
    let big = root.appending(path: "big.png")
    let small = root.appending(path: "small.jpg")
    try writePhoto(big, width: 640, height: 480, variant: 0, type: .png)
    try writePhoto(small, width: 240, height: 180, variant: 0, type: .jpeg)
    model.addSources([root])
    model.startScan()
    try await waitForIdle(model)
    model.preserve(small)
    model.markAutomatically()
    #expect(model.review.marked == [big])
    let stale = try #require(model.deletionPlan())
    model.previewThreshold(100)
    #expect(!model.canMove && !model.canStart && model.deletionPlan() == nil)
    model.deleteMarkedPermanently(stale, confirmation: "SİL")
    model.moveMarked(to: .holdingFolder)
    #expect(model.cleanupActivity == nil)
    model.finishThresholdEdit()
    #expect(model.review.marked.isEmpty && model.report?.groups.isEmpty == true)
    model.setSimilarityThreshold(90)
    try await waitForIdle(model)
    model.markAutomatically()
    #expect(model.review.marked == [big])
    model.deleteMarkedPermanently(stale, confirmation: "SİL")
    #expect(!model.isBusy)
    model.clearMarks()
    #expect(!model.canUndoAutomaticMarks && !model.canMove && model.review.isKeeper(small))
    model.selection = [small]
    model.markSelection()
    #expect(model.review.marked.isEmpty)
    model.preserve(big)
    model.markAutomatically()
    #expect(model.review.locked == [small, big] && model.review.marked.isEmpty)
    model.unlock(small)
    #expect(model.review.marked.isEmpty)
    model.markAutomatically()
    #expect(model.review.marked == [small])
    let extra = try fixture.directory("extra")
    model.addSources([extra])
    #expect(model.review.locked == [big])
    model.removeSource(extra)
    #expect(model.review.locked == [big])
    model.removeSource(root)
    #expect(model.review.locked.isEmpty)
    #expect(try exists(big))
    #expect(try exists(small))
}

@MainActor
@Test func failedDeletionDoesNotCarryMarksOrBytesIntoNextRound() async throws {
    let fixture = try ScanFixture()
    defer { fixture.cleanUp() }
    let root = try fixture.directory("set")
    let keeper = try fixture.write("set/keeper.jpg", bytes: Data([1]))
    let replaced = try fixture.write("set/replaced.jpg", bytes: Data([1]))
    let service = CleanupService(journalDirectory: try fixture.directory("journal"), volumeAt: MountedVolume.read,
                                 trash: { _ in Issue.record("Unexpected move"); return nil })
    let model = SweepModel(cleanup: service, defaults: try #require(UserDefaults(suiteName: UUID().uuidString)))
    model.addSources([root])
    model.setSimilarityThreshold(100)
    model.startScan()
    try await waitForIdle(model)
    model.preserve(keeper)
    let plan = try #require(model.deletionPlan())
    try Data([2, 3]).write(to: replaced, options: .atomic)
    model.deleteMarkedPermanently(plan, confirmation: "")
    try await waitForIdle(model)
    #expect(model.cleanupIssues.count == 1 && model.completedBytes == 0)
    #expect(model.review.marked.isEmpty && !model.canMove)
    model.markAutomatically()
    #expect(model.review.marked.isEmpty)
    #expect(try Data(contentsOf: replaced) == Data([2, 3]))
    #expect(try exists(keeper))
}

@MainActor
@Test func mixedDeletionRequiresConfirmationAndOnlyCountsCompletedBytes() async throws {
    let fixture = try ScanFixture()
    defer { fixture.cleanUp() }
    let root = try fixture.directory("media")
    let service = CleanupService(journalDirectory: try fixture.directory("journal"), volumeAt: MountedVolume.read,
                                 trash: { _ in Issue.record("Unexpected move"); return nil })
    let model = SweepModel(cleanup: service, defaults: try #require(UserDefaults(suiteName: UUID().uuidString)))
    let first = root.appending(path: "first.png")
    let second = root.appending(path: "second.jpg")
    try writePhoto(first, width: 640, height: 480, variant: 0, type: .png)
    try writePhoto(second, width: 240, height: 180, variant: 0, type: .jpeg)
    let exact = try fixture.write("media/a.mov", bytes: Data([1, 2]))
    let keep = try fixture.write("media/b.mov", bytes: Data([1, 2]))
    model.addSources([root])
    model.startScan()
    try await waitForIdle(model)
    model.selection = [exact, second]
    model.markSelection()
    let plan = try #require(model.deletionPlan())
    #expect(plan.exactCount == 1 && plan.similar == [second])
    #expect(plan.motionCount == 0 && plan.marked == [exact, second])
    #expect(plan.accepts("sil") && plan.accepts("SİL") && !plan.accepts(""))
    model.deleteMarkedPermanently(plan, confirmation: "")
    #expect(!model.isBusy)
    #expect(try exists(exact))
    try fixture.write("media/second.xmp", bytes: Data([1]))
    model.deleteMarkedPermanently(plan, confirmation: "SIL")
    try await waitForIdle(model)
    #expect(model.completedBytes == 2 && model.cleanupIssues.map(\.url) == [second])
    #expect(try !exists(exact))
    for file in [first, second, keep] { #expect(try exists(file)) }
    #expect(model.review.marked.isEmpty && model.history.isEmpty)
    #expect(model.report?.groups.count == 1)
}
