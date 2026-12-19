import Foundation
import Testing
@testable import VoidSweepCore

@Test func persistentIndexReusesOnlyUnchangedFilesAndKeepsExactResultsStable() async throws {
    let fixture = try ScanFixture()
    defer { fixture.cleanUp() }
    let root = try fixture.directory("pictures")
    let cache = fixture.root.appending(path: "index")
    let a = root.appending(path: "a.png")
    let b = root.appending(path: "b.png")
    let small = root.appending(path: "small.jpg")
    try writePhoto(a, width: 240, height: 180, variant: 0, type: .png)
    try FileManager.default.copyItem(at: a, to: b)
    try writePhoto(small, width: 120, height: 90, variant: 0, type: .jpeg)
    func scan() async throws -> ScanReport {
        let report = try await ExactDuplicateScanner(cacheDirectory: cache).scan(roots: [root])
        let index = try await PhotoSimilarityIndex(report: report)
        return try index.results(from: report, threshold: 90)
    }
    let cold = try await scan()
    #expect(!cold.cacheUnavailable)
    #expect(cold.reusedDigests == 0)
    #expect(cold.reusedVisuals == 0)
    let warm = try await scan()
    #expect(warm.reusedDigests == 2)
    #expect(warm.reusedVisuals == 2)
    #expect(warm.groups.map(\.id) == cold.groups.map(\.id))
    #expect(warm.groups.first?.files.count == 3)

    let oldDate = try FileSnapshot(url: a).modificationDate
    let size = try Data(contentsOf: a).count
    try Data(repeating: 17, count: size).write(to: a, options: .atomic)
    try FileManager.default.setAttributes([.modificationDate: oldDate], ofItemAtPath: a.path())
    let exact = try await ExactDuplicateScanner(cacheDirectory: cache).scan(roots: [root])
    #expect(exact.reusedDigests == 1)
    #expect(exact.groups.isEmpty)
    let changed = try await scan()
    #expect(changed.issueCount == 1)
    #expect(changed.reusedVisuals == 1)
    #expect(Set(changed.groups.flatMap(\.files).map(\.id)) == [b, small])
}

@Test func damagedIndexFallsBackToFreshAnalysisWithoutTouchingTheJournal() async throws {
    let fixture = try ScanFixture()
    defer { fixture.cleanUp() }
    let root = try fixture.directory("source")
    let directory = try fixture.directory("cache")
    let corrupt = try fixture.write("cache/analysis.sqlite", bytes: Data(repeating: 23, count: 2_048))
    let journal = try fixture.write("undo.json", bytes: Data([1, 2]))
    try fixture.write("source/a.jpg", bytes: Data([1]))
    try fixture.write("source/b.jpg", bytes: Data([1]))
    let report = try await ExactDuplicateScanner(cacheDirectory: directory).scan(roots: [root])
    #expect(report.cacheUnavailable)
    #expect(report.groups.count == 1)
    #expect(report.reusedDigests == 0)
    #expect(try Data(contentsOf: corrupt).count == 2_048)
    #expect(try Data(contentsOf: journal) == Data([1, 2]))
}

@Test func interruptionRetainsCommittedWorkAndOfflineScanDoesNotPublishOldFiles() async throws {
    let fixture = try ScanFixture()
    defer { fixture.cleanUp() }
    let root = try fixture.directory("share")
    let scanner = ExactDuplicateScanner(cacheDirectory: fixture.root.appending(path: "cache"))
    let source = root.appending(path: "a.png")
    try writePhoto(source, width: 240, height: 180, variant: 0, type: .png)
    try FileManager.default.copyItem(at: source, to: root.appending(path: "b.png"))
    try writePhoto(root.appending(path: "pending.jpg"), width: 90, height: 60, variant: 1, type: .jpeg)
    let before = try await scanner.scan(roots: [root])
    let task = Task.detached {
        try await PhotoSimilarityIndex(report: before) { progress in
            if progress.completed == 1 && progress.total == 2 {
                withUnsafeCurrentTask { $0?.cancel() }
            }
        }
    }
    await #expect(throws: CancellationError.self) { try await task.value }
    let offline = fixture.root.appending(path: "offline")
    try FileManager.default.moveItem(at: root, to: offline)
    let missing = try await scanner.scan(roots: [root])
    #expect(missing.issueCount == 1)
    #expect(missing.groups.isEmpty)
    try FileManager.default.moveItem(at: offline, to: root)
    try writePhoto(root.appending(path: "new.png"), width: 48, height: 48, variant: 1, type: .png)
    let after = try await scanner.scan(roots: [root])
    #expect(after.reusedDigests == 2)
    let resumed = try await PhotoSimilarityIndex(report: after)
    #expect(resumed.reusedVisuals == 1)
    #expect(after.mediaCount == 4)
    #expect(after.groups.count == 1)
}

@Test func readBudgetBacksOffAndKeepsHardwareBound() {
    var budget = ReadBudget(limit: 3)
    #expect(budget.width == 1)
    for rate in [10.0, 15, 18] { budget.adjust(rate: rate, failed: false) }
    #expect(budget.width == 3)
    budget.adjust(rate: 6, failed: false)
    #expect(budget.width == 1)
    budget.adjust(rate: 8, failed: false)
    #expect(budget.width == 2)
    budget.adjust(rate: 9, failed: true)
    #expect(budget.width == 1)
}

@Test func parallelScanProcessesEveryCandidateOnceAndPreservesOrdering() async throws {
    let fixture = try ScanFixture()
    defer { fixture.cleanUp() }
    for i in 0..<80 {
        try fixture.write("item-\(i).jpg", bytes: Data([UInt8(i % 20)]))
    }
    var counts: [Int] = []
    let report = try await ExactDuplicateScanner().scan(roots: [fixture.root]) { p in
        if p.phase == .comparing { counts.append(p.comparedCount) }
    }
    #expect(counts == counts.sorted())
    #expect(counts.last == 80)
    #expect(report.groups.count == 20)
    #expect(report.groups.allSatisfy { $0.files.count == 4 })
    #expect(report.groups.first?.files.map(\.name) == ["item-0.jpg", "item-20.jpg", "item-40.jpg", "item-60.jpg"])
}

@Test func visualBudgetConfirmsSlowdownsButRespondsImmediatelyToReadErrors() {
    var budget = ReadBudget(limit: 4, workload: .visual)
    for _ in 0..<6 { budget.adjust(rate: 12, failed: false) }
    #expect(budget.width == 4)
    budget.adjust(rate: 3, failed: false)
    #expect(budget.width == 4)
    budget.adjust(rate: 12, failed: false)
    budget.adjust(rate: 3, failed: false)
    #expect(budget.width == 4)
    budget.adjust(rate: 4, failed: false)
    #expect(budget.width == 2)
    budget.adjust(rate: 5, failed: false)
    #expect(budget.width == 3)
    budget.adjust(rate: 1, failed: true)
    #expect(budget.width == 1)
    budget.adjust(rate: 0, failed: true)
    #expect(budget.width == 1)
}

@Test func cacheHitWindowsRampWithinLimitsAndDoNotPenalizeSubsequentMisses() {
    for workload in [ReadBudget.Workload.digest, .visual] {
        var budget = ReadBudget(limit: 6, workload: workload)
        for expected in [2, 4, 6, 6] {
            budget.adjust(rate: 1000, failed: false, allReused: true)
            #expect(budget.width == expected)
        }
        budget.adjust(rate: 1, failed: false)
        #expect(budget.width == 6)
        budget.adjust(rate: 1, failed: true)
        #expect(budget.width == 3)
    }
}

@Test func sharedLookupSeparatesConcurrentHitsMissesAndReplacements() async throws {
    let fixture = try ScanFixture()
    defer { fixture.cleanUp() }
    let cache = try #require(ScanCache(directory: fixture.root))
    let keys = (0..<128).map { ScanCache.Key(slot: "item-\($0)", stamp: "original") }
    for (i, key) in keys.enumerated() { await cache.store(i, key: key) }
    await withTaskGroup(of: Bool.self) { group in
        for (i, key) in keys.enumerated() {
            group.addTask {
                let stale = ScanCache.Key(slot: key.slot, stamp: "stale")
                let miss = await cache.read(Int.self, key: stale)
                let hit = await cache.read(Int.self, key: key)
                return miss == nil && hit == i
            }
        }
        for await correct in group { #expect(correct) }
    }
    let updated = ScanCache.Key(slot: keys[0].slot, stamp: "new")
    await cache.store(512, key: updated)
    #expect(await cache.read(Int.self, key: keys[0]) == nil)
    #expect(await cache.read(Int.self, key: updated) == 512)
    #expect(await !cache.failed)
}
