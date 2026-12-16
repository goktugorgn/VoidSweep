import Foundation
import ImageIO
import Testing
import UniformTypeIdentifiers
@testable import VoidSweepCore

@Test func resizedAndReencodedPhotosGroupBelowOneHundredAndKeepHigherResolution() async throws {
    let fixture = try ScanFixture()
    defer { fixture.cleanUp() }
    let source = fixture.root.appending(path: "a-original.png")
    let exact = fixture.root.appending(path: "b-exact.png")
    let resized = fixture.root.appending(path: "c-smaller.jpg")
    let unrelated = fixture.root.appending(path: "d-other.png")
    let secondExact = fixture.root.appending(path: "e-other-copy.png")

    try writePhoto(source, width: 640, height: 480, variant: 0, type: .png)
    try FileManager.default.copyItem(at: source, to: exact)
    try writePhoto(resized, width: 240, height: 180, variant: 0, type: .jpeg)
    try writePhoto(unrelated, width: 640, height: 480, variant: 1, type: .png)
    try FileManager.default.copyItem(at: unrelated, to: secondExact)
    try FileManager.default.setAttributes([.modificationDate: Date(timeIntervalSince1970: 100)], ofItemAtPath: source.path())
    try FileManager.default.setAttributes([.modificationDate: Date(timeIntervalSince1970: 200)], ofItemAtPath: exact.path())
    try FileManager.default.setAttributes([.modificationDate: Date(timeIntervalSince1970: 300)], ofItemAtPath: resized.path())

    let exactReport = try await ExactDuplicateScanner().scan(roots: [fixture.root])
    let index = try await PhotoSimilarityIndex(report: exactReport)
    let strict = try index.results(from: exactReport, threshold: 100)
    #expect(strict.groups.count == 2)
    #expect(strict.groups.allSatisfy { $0.match == .exact && $0.files.count == 2 })

    let result = try index.results(from: exactReport, threshold: 90)
    let similar = try #require(result.groups.first)
    guard case .similar(let score) = similar.match else {
        Issue.record("Expected a visual match at 90")
        return
    }
    #expect((90...99).contains(score))
    #expect(result.groups.count == 2)
    #expect(Set(similar.files.map(\.id)) == [source, exact, resized])
    #expect(result.groups.filter { $0.match == .exact }.flatMap(\.files).map(\.id) == [unrelated, secondExact])
    #expect(Set(result.groups.flatMap(\.files).map(\.id)).count == 5)

    var review = ReviewMarks(groups: result.groups)
    review.markAutomatically()
    #expect(review.isKeeper(exact))
    #expect(review.marked.contains(resized))
    #expect(review.marked.contains(source))
    #expect(try index.results(from: exactReport, threshold: score + 1).groups.allSatisfy { $0.match == .exact })

    let remaining = try index.results(from: exactReport, threshold: 90, excluding: [source, exact])
    #expect(remaining.groups.count == 1)
    #expect(remaining.groups.first?.match == .exact)
}

@Test func sameResolutionPrefersLosslessPhotoOverANewerLossyExport() async throws {
    let fixture = try ScanFixture()
    defer { fixture.cleanUp() }
    let png = fixture.root.appending(path: "photo.png")
    let jpeg = fixture.root.appending(path: "photo.jpg")
    try writePhoto(png, width: 320, height: 240, variant: 0, type: .png)
    try writePhoto(jpeg, width: 320, height: 240, variant: 0, type: .jpeg)
    try FileManager.default.setAttributes([.modificationDate: Date(timeIntervalSince1970: 100)], ofItemAtPath: png.path())
    try FileManager.default.setAttributes([.modificationDate: Date(timeIntervalSince1970: 200)], ofItemAtPath: jpeg.path())
    let exact = try await ExactDuplicateScanner().scan(roots: [fixture.root])
    let index = try await PhotoSimilarityIndex(report: exact)
    let result = try index.results(from: exact, threshold: 90)
    var review = ReviewMarks(groups: result.groups)
    review.markAutomatically()
    #expect(review.isKeeper(png))
    #expect(review.marked == [jpeg])
}

func writePhoto(_ path: URL, width: Int, height: Int, variant: Int, type: UTType) throws {
    let context = try #require(CGContext(
        data: nil, width: width, height: height, bitsPerComponent: 8, bytesPerRow: 0,
        space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue
    ))
    context.scaleBy(x: Double(width), y: Double(height))
    context.setFillColor(red: variant == 0 ? 0.2 : 0.85, green: 0.65, blue: variant == 0 ? 0.8 : 0.1, alpha: 1)
    context.fill(CGRect(x: 0, y: 0, width: 1, height: 1))
    context.setFillColor(red: 0.1, green: 0.2, blue: 0.3, alpha: 1)
    context.fillEllipse(in: variant == 0
        ? CGRect(x: 0.05, y: 0.18, width: 0.7, height: 0.75)
        : CGRect(x: 0.70, y: 0.60, width: 0.25, height: 0.35))
    for stripe in 0..<7 {
        context.setFillColor(red: Double(stripe) / 7, green: 0.25, blue: 0.45, alpha: 1)
        context.fill(variant == 0
            ? CGRect(x: 0.08 + Double(stripe) * 0.12, y: 0.08, width: 0.06, height: 0.3)
            : CGRect(x: 0.0, y: 0.08 + Double(stripe) * 0.09, width: 0.65, height: 0.05))
    }
    let image = try #require(context.makeImage())
    let destination = try #require(CGImageDestinationCreateWithURL(path as CFURL, type.identifier as CFString, 1, nil))
    let properties = [kCGImageDestinationLossyCompressionQuality as String: 0.82] as CFDictionary
    CGImageDestinationAddImage(destination, image, properties)
    #expect(CGImageDestinationFinalize(destination))
}

@Test func hammingCandidatesMatchExhaustiveSearchAtEveryVisualThreshold() {
    var state: UInt64 = 123
    var hashes = (0..<256).map { _ in
        state = state &* 6_364_136_223_846_793_005 &+ 1
        return state >> 1
    }
    // Exercise exact collisions, every distance and changes spread across blocks.
    let query = hashes[0]
    for distance in 0...63 {
        hashes.append(query ^ ((UInt64(1) << distance) - 1))
    }
    hashes.append(query ^ 0x1001_0010_0100_1001)
    for threshold in 10..<100 {
        let radius = PhotoFingerprint.maximumHashDistance(at: threshold)
        var index = HammingIndex(radius: radius)
        for hash in hashes { index.insert(hash) }
        for probe in hashes.prefix(8) {
            let expected = hashes.indices.filter {
                135 * (probe ^ hashes[$0]).nonzeroBitCount <= 63 * (100 - threshold)
            }
            #expect(index.matches(probe).sorted() == expected)
        }
    }
}

@Test func similarPhotosMustMatchTheAnchorDirectlyAndRespectAspectRatio() async throws {
    let fixture = try ScanFixture()
    defer { fixture.cleanUp() }
    // Uniform grays have the same structural hash. At 90%, adjacent shades
    // match but the darkest and lightest do not.
    let space = try #require(CGColorSpace(name: CGColorSpace.sRGB))
    for (name, width, height, gray) in [
        ("a", 400, 300, 0.4), ("b", 320, 240, 0.46), ("c", 240, 180, 0.52), ("d", 100, 200, 0.4)
    ] {
        let context = try #require(CGContext(
            data: nil, width: width, height: height, bitsPerComponent: 8, bytesPerRow: 0,
            space: space, bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue
        ))
        context.setFillColor(red: gray, green: gray, blue: gray, alpha: 1)
        context.fill(CGRect(x: 0, y: 0, width: width, height: height))
        let file = fixture.root.appending(path: "\(name).png")
        let writer = try #require(CGImageDestinationCreateWithURL(file as CFURL, UTType.png.identifier as CFString, 1, nil))
        CGImageDestinationAddImage(writer, try #require(context.makeImage()), nil)
        try #require(CGImageDestinationFinalize(writer))
    }
    let report = try await ExactDuplicateScanner().scan(roots: [fixture.root])
    let index = try await PhotoSimilarityIndex(report: report)
    let regular = try index.results(from: report, threshold: 90)
    #expect(regular.groups.flatMap(\.files).map(\.name) == ["a.png", "b.png"])
    let broad = try index.results(from: report, threshold: 10)
    #expect(broad.groups.flatMap(\.files).map(\.name) == ["a.png", "b.png", "c.png"])
}

@Test func visualIndexUsesFallbackCopyAndDoesNotRereadFilesWhenRegrouping() async throws {
    let fixture = try ScanFixture()
    defer { fixture.cleanUp() }
    let first = fixture.root.appending(path: "a.png")
    let second = fixture.root.appending(path: "b.png")
    let resized = fixture.root.appending(path: "c.jpg")
    try writePhoto(first, width: 640, height: 480, variant: 0, type: .png)
    try FileManager.default.copyItem(at: first, to: second)
    try writePhoto(resized, width: 240, height: 180, variant: 0, type: .jpeg)
    let report = try await ExactDuplicateScanner().scan(roots: [fixture.root])
    try FileManager.default.removeItem(at: first)
    var progress: [PhotoSimilarityIndex.Progress] = []
    let index = try await PhotoSimilarityIndex(report: report) { progress.append($0) }
    #expect(progress.first?.total == 2)
    #expect(progress.last?.completed == 2)
    try FileManager.default.removeItem(at: second)
    try FileManager.default.removeItem(at: resized)
    let cached = try index.results(from: report, threshold: 90, excluding: [first])
    #expect(cached.issueCount == 0)
    #expect(cached.groups.first?.files.map(\.id) == [second, resized])
}

@Test func cancelledFingerprintWorkAndRegroupingThrowCancellation() async throws {
    let fixture = try ScanFixture()
    defer { fixture.cleanUp() }
    try writePhoto(fixture.root.appending(path: "a.png"), width: 40, height: 30, variant: 0, type: .png)
    let report = try await ExactDuplicateScanner().scan(roots: [fixture.root])
    let task = Task.detached {
        try await PhotoSimilarityIndex(report: report) { _ in
            withUnsafeCurrentTask { $0?.cancel() }
        }
    }
    await #expect(throws: CancellationError.self) { try await task.value }
    let index = try await PhotoSimilarityIndex(report: report)
    let grouping = Task.detached {
        withUnsafeCurrentTask { $0?.cancel() }
        return try index.results(from: report, threshold: 90)
    }
    await #expect(throws: CancellationError.self) { try await grouping.value }
}
