import Foundation
import Testing
@testable import VoidSweepCore

@Test func groupsMatchingBytesAcrossRootsAndIgnoresSameSizeDifferences() throws {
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

    let report = try ExactDuplicateScanner().scan(
        roots: [nested.deletingLastPathComponent(), nested, network]
    )

    #expect(report.photoCount == 4)
    #expect(report.issueCount == 0)
    let group = try #require(report.groups.first)
    #expect(report.groups.count == 1)
    #expect(Set(group.files.map(\.url)) == Set([original, copy]))
}

@Test func reportsMissingFoldersWhileReturningMatchesFromAvailableFolders() throws {
    let fixture = try ScanFixture()
    defer { fixture.cleanUp() }
    let root = try fixture.directory("available")
    try fixture.write("available/a.heic", bytes: Data([1, 2, 3]))
    try fixture.write("available/b.heic", bytes: Data([1, 2, 3]))
    let missing = fixture.root.appending(path: "missing")

    let report = try ExactDuplicateScanner().scan(roots: [missing, root])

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
        try ExactDuplicateScanner().scan(roots: [root]) { progress in
            if progress.phase == .comparing {
                withUnsafeCurrentTask { $0?.cancel() }
            }
        }
    }
    await #expect(throws: CancellationError.self) { try await scan.value }
}

@Test func bulkMarkingPreservesAnUnmarkedCopyAndAllowsChangingTheKeeper() throws {
    let fixture = try ScanFixture()
    defer { fixture.cleanUp() }
    let root = try fixture.directory("photos")
    let first = try fixture.write("photos/a.png", bytes: Data([1]))
    let second = try fixture.write("photos/b.png", bytes: Data([1]))
    let third = try fixture.write("photos/c.png", bytes: Data([1]))

    let report = try ExactDuplicateScanner().scan(roots: [root])
    var review = ReviewMarks(groups: report.groups)
    #expect(review.mark([first, second, third]) == 1)
    #expect(review.marked == Set([second, third]))
    #expect(review.mark([first]) == 1)

    review.unmark([second])
    #expect(review.mark([first]) == 0)
    #expect(review.marked == Set([first, third]))
}

private struct ScanFixture {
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
