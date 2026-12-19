import Foundation
import Testing
@testable import VoidSweepCore

@Test func groupsMatchingBytesAcrossRootsAndIgnoresSameSizeDifferences() async throws {
    let fixture = try ScanFixture()
    defer { fixture.cleanUp() }
    let nested = try fixture.directory("local/travel")
    let network = try fixture.directory("share/family")
    let block = Data(repeating: 65, count: 1_048_576)
    let original = try fixture.write("local/travel/DSC.ARW", bytes: block + [1])
    let copy = try fixture.write("share/family/renamed.arw", bytes: block + [1])
    try fixture.write("share/family/different.arw", bytes: block + [2])
    try fixture.write("share/family/not-a-photo.txt", bytes: block + [1])
    try fixture.write("share/family/unique.jpg", bytes: Data([9, 8]))
    try FileManager.default.createSymbolicLink(
        at: nested.appending(path: "linked.arw"), withDestinationURL: original
    )
    try fixture.write("local/travel/.hidden.arw", bytes: block + [1])

    let report = try await ExactDuplicateScanner().scan(
        roots: [nested.deletingLastPathComponent(), nested, network]
    )

    #expect(report.mediaCount == 4)
    #expect(report.issueCount == 0)
    let group = try #require(report.groups.first)
    #expect(report.groups.count == 1)
    #expect(Set(group.files.map(\.url)) == Set([original, copy]))
}

@Test func discoveryKeepsAbsoluteIdentitiesAndExcludesOnlyTheRecycleSubtree() async throws {
    let fixture = try ScanFixture()
    defer { fixture.cleanUp() }
    let nested = try fixture.directory("Aile #1")
    let recycle = try fixture.directory("Aile #1/Çöp")
    _ = try fixture.directory("Aile #1/Çöp/alt")
    _ = try fixture.directory("Aile #1/Çöp arşivi")
    let first = try fixture.write("Aile #1/%20 gerçek.jpg", bytes: Data([1, 2]))
    let second = try fixture.write("Aile #1/Çöp arşivi/kopya.jpg", bytes: Data([1, 2]))
    try fixture.write("Aile #1/Çöp/alt/hidden.jpg", bytes: Data([1, 2]))
    try FileManager.default.createSymbolicLink(
        at: nested.appending(path: "link"), withDestinationURL: recycle
    )

    let report = try await ExactDuplicateScanner().scan(
        roots: [nested.appending(path: ".."), nested, recycle],
        excludingRecycleFolder: nested.appending(path: "Çöp arşivi/../Çöp")
    )

    #expect(report.issueCount == 0)
    #expect(report.mediaCount == 2)
    #expect(report.groups.count == 1)
    #expect(Set(report.candidates.map(\.url)) == Set([first, second]))
    #expect(report.candidates.allSatisfy { $0.url.baseURL == nil && $0.url == $0.url.standardizedFileURL })
}

@Test func reportsMissingFoldersWhileReturningMatchesFromAvailableFolders() async throws {
    let fixture = try ScanFixture()
    defer { fixture.cleanUp() }
    let root = try fixture.directory("available")
    try fixture.write("available/a.heic", bytes: Data([1, 2, 3]))
    try fixture.write("available/b.heic", bytes: Data([1, 2, 3]))
    let missing = fixture.root.appending(path: "missing")

    let report = try await ExactDuplicateScanner().scan(roots: [missing, root])

    #expect(report.groups.count == 1)
    #expect(report.issueCount == 1)
    #expect(report.issues.first?.url.path() == missing.path())
}

@Test func stopsBeforeComparisonWhenCancelled() async throws {
    let fixture = try ScanFixture()
    defer { fixture.cleanUp() }
    let root = try fixture.directory("photos")
    try fixture.write("photos/a.jpg", bytes: Data([1]))
    try fixture.write("photos/b.jpg", bytes: Data([1]))

    let scan = Task.detached {
        try await ExactDuplicateScanner().scan(roots: [root]) { progress in
            if progress.phase == .comparing {
                withUnsafeCurrentTask { $0?.cancel() }
            }
        }
    }
    await #expect(throws: CancellationError.self) { try await scan.value }
}

@Test func bulkMarkingPreservesAnUnmarkedCopyAndAllowsChangingTheKeeper() async throws {
    let fixture = try ScanFixture()
    defer { fixture.cleanUp() }
    let root = try fixture.directory("photos")
    let first = try fixture.write("photos/a.png", bytes: Data([1]))
    let second = try fixture.write("photos/b.png", bytes: Data([1]))
    let third = try fixture.write("photos/c.png", bytes: Data([1]))

    let report = try await ExactDuplicateScanner().scan(roots: [root])
    var review = ReviewMarks(groups: report.groups)
    #expect(review.mark([first, second, third]) == 1)
    #expect(review.marked == Set([second, third]))
    #expect(review.mark([first]) == 1)

    review.unmark([second])
    #expect(review.mark([first]) == 0)
    #expect(review.marked == Set([first, third]))
}

struct ScanFixture {
    let root: URL

    init() throws {
        root = FileManager.default.temporaryDirectory.resolvingSymlinksInPath()
            .appending(path: "VoidSweepTests-\(UUID().uuidString)", directoryHint: .isDirectory)
        try FileManager.default.createDirectory(at: root, withIntermediateDirectories: false)
    }

    func directory(_ name: String) throws -> URL {
        let directory = root.appending(path: name, directoryHint: .isDirectory)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        return directory
    }

    @discardableResult
    func write(_ name: String, bytes: Data) throws -> URL {
        let url = root.appending(path: name, directoryHint: .notDirectory)
        try bytes.write(to: url)
        return url
    }

    func cleanUp() {
        try? FileManager.default.removeItem(at: root)
    }
}

@Test func scanSkipsHiddenEmptyPackageAndTrashContentsAndReportsFinalProgress() async throws {
    let fixture = try ScanFixture()
    defer { fixture.cleanUp() }
    for name in [".hidden", "#Recycle", "Test.app", ".Trashes", ".VoidSweep-Quarantine", ".VoidSweep-Recycle"] {
        _ = try fixture.directory(name)
        try fixture.write("\(name)/ignored.png", bytes: Data([1]))
    }
    try fixture.write("empty.png", bytes: Data())
    try fixture.write("movie.MOV", bytes: Data([1, 2]))
    try fixture.write("a.png", bytes: Data([1]))
    try fixture.write("b.PNG", bytes: Data([1]))
    var updates: [ScanProgress] = []
    let report = try await ExactDuplicateScanner().scan(roots: [fixture.root]) { updates.append($0) }
    #expect(report.mediaCount == 3)
    #expect(report.groups.count == 1)
    #expect(updates.first?.phase == .discovering)
    let last = try #require(updates.last)
    #expect(last.phase == .comparing)
    #expect(last.mediaCount == 3)
    #expect(last.candidateCount == 2)
    #expect(last.comparedCount == 2)
}

@Test func errorsAreCountedBeyondTheDetailLimitAndDoNotMaskOtherResults() async throws {
    let fixture = try ScanFixture()
    defer { fixture.cleanUp() }
    let missing = (0..<260).map { fixture.root.appending(path: "missing-\($0)", directoryHint: .isDirectory) }
    let file = try fixture.write("x.jpg", bytes: Data([1]))
    try fixture.write("y.jpg", bytes: Data([1]))
    let report = try await ExactDuplicateScanner().scan(roots: missing + [file, fixture.root])
    #expect(report.issueCount == 261)
    #expect(report.issues.count == 250)
    #expect(report.groups.count == 1)
    let index = try await PhotoSimilarityIndex(report: report)
    let visual = try index.results(from: report, threshold: 90)
    #expect(visual.issueCount == 262)
    #expect(visual.issues.count == 250)
    #expect(visual.groups.first?.match == .exact)
}

@Test func symlinkSubstitutedAfterDiscoveryIsRejectedDuringHashing() async throws {
    let fixture = try ScanFixture()
    defer { fixture.cleanUp() }
    let original = try fixture.write("a.png", bytes: Data([1]))
    let swapped = try fixture.write("b.png", bytes: Data([1]))
    try fixture.write("c.png", bytes: Data([1]))
    let report = try await ExactDuplicateScanner().scan(roots: [fixture.root]) { progress in
        guard progress.phase == .comparing, progress.comparedCount == 0 else { return }
        do {
            try FileManager.default.removeItem(at: swapped)
            try FileManager.default.createSymbolicLink(at: swapped, withDestinationURL: original)
        } catch { Issue.record(error) }
    }
    #expect(report.issues.map(\.url) == [swapped])
    #expect(report.groups.first?.files.count == 2)
    #expect(report.groups.first?.files.contains { $0.id == swapped } == false)
}

@Test func skipsSynologyMetadataEvenWhenExplicitlySelectedOrCached() async throws {
    let fixture = try ScanFixture()
    defer { fixture.cleanUp() }
    let root = try fixture.directory("share")
    let metadata = try fixture.directory("share/Album/@eaDir")
    let nested = try fixture.directory("share/Album/@eaDir/photo.jpg")
    _ = try fixture.directory("share/@EADIR")
    _ = try fixture.directory("share/@eaDir-backup")
    let a = try fixture.write("share/Album/photo.jpg", bytes: Data([7]))
    let b = try fixture.write("share/@eaDir-backup/photo.jpg", bytes: Data([7]))
    try fixture.write("share/Album/@eaDir/photo.jpg/SYNOPHOTO_THUMB_XL.jpg", bytes: Data([7]))
    try fixture.write("share/@EADIR/preview.mov", bytes: Data([7]))
    let scanner = ExactDuplicateScanner(cacheDirectory: try fixture.directory("cache"))
    _ = try await scanner.scan(roots: [nested])
    let report = try await scanner.scan(roots: [root, metadata, nested])
    #expect(report.mediaCount == 2)
    #expect(report.issueCount == 0)
    #expect(Set(report.groups.flatMap(\.files).map(\.url)) == [a, b])
    let excluded = try await scanner.scan(roots: [metadata, nested])
    #expect(excluded.mediaCount == 0)
    #expect(excluded.candidates.isEmpty)
}
