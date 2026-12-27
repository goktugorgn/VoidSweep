import AVFoundation
import ImageIO
import Testing
import UniformTypeIdentifiers
@testable import VoidSweepCore

private let levels: [UInt8] = [30, 80, 130, 180, 230]

private func writeGIF(_ url: URL, shades: [UInt8], delay: Double = 0.2) throws {
    let writer = try #require(CGImageDestinationCreateWithURL(url as CFURL, UTType.gif.identifier as CFString, shades.count, nil))
    let props = [kCGImagePropertyGIFDictionary: [kCGImagePropertyGIFDelayTime: delay]] as CFDictionary
    let colorSpace = try #require(CGColorSpace(name: CGColorSpace.sRGB))
    let context = try #require(CGContext(data: nil, width: 120, height: 80, bitsPerComponent: 8, bytesPerRow: 0,
                                         space: colorSpace, bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue))
    for shade in shades {
        let gray = Double(shade) / 255
        context.setFillColor(red: gray, green: gray, blue: gray, alpha: 1)
        context.fill(CGRect(x: 0, y: 0, width: 120, height: 80))
        CGImageDestinationAddImage(writer, try #require(context.makeImage()), props)
    }
    try #require(CGImageDestinationFinalize(writer))
}

@Test func motionAutoMarksLowerResolutionGIFAndOneOfTwoIdenticalVideos() async throws {
    let fixture = try ScanFixture()
    defer { fixture.cleanUp() }
    let root = try fixture.directory("media")
    let gif = root.appending(path: "animation.gif")
    let mp4 = root.appending(path: "movie.mp4")
    let copy = root.appending(path: "copy.mp4")
    try writeGIF(gif, shades: levels)
    // Synthetic H.264 fixture: 240×160, five gray levels at 200 ms each.
    // Use the encoded bytes so the test also runs without a hardware encoder.
    let encoded = try #require(Bundle.module.url(forResource: "Grays", withExtension: "mp4"))
    try FileManager.default.copyItem(at: encoded, to: mp4)
    try FileManager.default.copyItem(at: mp4, to: copy)
    let scanner = ExactDuplicateScanner(cacheDirectory: fixture.root.appending(path: "cache"))
    let exact = try await scanner.scan(roots: [root])
    let index = try await PhotoSimilarityIndex(report: exact)
    let strict = try index.results(from: exact, threshold: 100)
    #expect(strict.groups.count == 1)
    #expect(strict.groups.first?.match == .exact)
    #expect(Set(strict.groups.flatMap(\.files).map(\.url)) == [mp4, copy])
    let report = try index.results(from: exact, threshold: 90)
    #expect(report.issueCount == 0, "\(report.issues.map(\.message))")
    let group = try #require(report.groups.first)
    guard case .motion = group.match else { Issue.record("Expected a motion group"); return }
    #expect(Set(group.files.map(\.id)) == [gif, mp4, copy])
    var review = ReviewMarks(groups: report.groups)
    review.markAutomatically()
    #expect(review.marked.count == 2)
    #expect(review.marked.contains(gif))
    let keeper = try #require([mp4, copy].first { review.isKeeper($0) })
    review.preserve(gif)
    #expect(review.isKeeper(gif))
    review.markAutomatically()
    #expect(review.isKeeper(gif))
    #expect(review.marked == [mp4, copy])
    review.unlock(gif)
    review.markAutomatically()
    #expect(review.isKeeper(keeper))
    #expect(review.marked.count == 2)
    #expect(review.mark([mp4, copy]) == 1)
    let again = try await scanner.scan(roots: [root])
    let reused = try await PhotoSimilarityIndex(report: again)
    #expect(reused.reusedVisuals == 2)
    #expect(try reused.results(from: again, threshold: 90).groups.first?.match == group.match)
}

@Test func motionRejectsDifferentLaterFramesDurationsAndStillImages() async throws {
    let fixture = try ScanFixture()
    defer { fixture.cleanUp() }
    try writeGIF(fixture.root.appending(path: "short.gif"), shades: levels)
    try writeGIF(fixture.root.appending(path: "long.gif"), shades: levels, delay: 0.5)
    try writeGIF(fixture.root.appending(path: "other.gif"), shades: [30, 230, 220, 180, 120])
    try writeGIF(fixture.root.appending(path: "still.gif"), shades: [30])
    let report = try await ExactDuplicateScanner().scan(roots: [fixture.root])
    let index = try await PhotoSimilarityIndex(report: report)
    let visual = try index.results(from: report, threshold: 90)
    #expect(visual.issueCount == 0)
    #expect(visual.groups.isEmpty)
}

@Test func unreadableVideoKeepsByteMatchesAvailable() async throws {
    let fixture = try ScanFixture()
    defer { fixture.cleanUp() }
    try fixture.write("a.mp4", bytes: Data([1]))
    try fixture.write("b.mp4", bytes: Data([1]))
    let report = try await ExactDuplicateScanner().scan(roots: [fixture.root])
    let index = try await PhotoSimilarityIndex(report: report)
    let visual = try index.results(from: report, threshold: 80)
    #expect(visual.issueCount == 1)
    #expect(visual.groups.first?.match == .exact)
    #expect(try index.results(from: report, threshold: 100).issueCount == 0)
}

@Test func webPSeparatesStillAndMotionAndReplacesLegacyPrimaryFrameCache() async throws {
    let fixture = try ScanFixture()
    defer { fixture.cleanUp() }
    let root = try fixture.directory("media")
    func sample(_ name: String, _ ext: String, as filename: String) throws -> URL {
        let source = try #require(Bundle.module.url(forResource: name, withExtension: ext))
        let destination = root.appending(path: filename)
        try FileManager.default.copyItem(at: source, to: destination)
        return destination
    }
    let animation = try sample("Grays", "webp", as: "moving.WeBP")
    let still = try sample("Still", "webp", as: "still.webp")
    let video = try sample("Grays", "mp4", as: "clip.mp4")
    let gif = root.appending(path: "moving.gif")
    let single = root.appending(path: "single.gif")
    try writeGIF(gif, shades: levels)
    try writeGIF(single, shades: [30])
    let scanner = ExactDuplicateScanner(cacheDirectory: fixture.root.appending(path: "cache"))
    let exact = try await scanner.scan(roots: [root])
    #expect(exact.mediaCount == 5)
    #expect(exact.groups.isEmpty)

    let file = MediaFile(url: animation, scanRoot: root, kind: .photo, snapshot: try FileSnapshot(url: animation))
    let cache = try #require(exact.cache)
    let legacyKey = await cache.key(for: file, purpose: "visual-v1")
    let old = MediaFingerprint(frames: [try PhotoFingerprint.read(file)], duration: nil)
    await cache.store(old, key: try #require(legacyKey))
    let index = try await PhotoSimilarityIndex(report: exact)
    #expect(index.reusedVisuals == 0)
    let result = try index.results(from: exact, threshold: 90)
    #expect(result.issueCount == 0)
    #expect(result.groups.count == 2)
    let motion = try #require(result.groups.first { $0.files.contains { $0.url == animation } })
    guard case .motion = motion.match else { Issue.record("Expected animated WebP"); return }
    #expect(Set(motion.files.map(\.url)) == [gif, video, animation])
    let photo = try #require(result.groups.first { $0.files.contains { $0.url == still } })
    guard case .similar = photo.match else { Issue.record("Expected still WebP"); return }
    #expect(Set(photo.files.map(\.url)) == [still, single])
    var review = ReviewMarks(groups: result.groups)
    review.markAutomatically()
    #expect(review.marked.intersection([gif, video, animation]).count == 2)
    #expect(review.isKeeper(motion.files[0].url))
    #expect(review.marked.count == 3)
    let again = try await scanner.scan(roots: [root])
    let loaded = try await PhotoSimilarityIndex(report: again)
    #expect(loaded.reusedVisuals == 5)
    #expect(try loaded.results(from: again, threshold: 100).groups.isEmpty)
    #expect(try loaded.results(from: again, threshold: 90).groups.map(\.match) == result.groups.map(\.match))
}

@Test func shortAnimationPreservesRepeatedTimeSamples() async throws {
    let fixture = try ScanFixture()
    defer { fixture.cleanUp() }
    let url = fixture.root.appending(path: "two.gif")
    try writeGIF(url, shades: [30, 230])
    let file = MediaFile(url: url, scanRoot: fixture.root, kind: .photo, snapshot: try FileSnapshot(url: url))
    let fingerprint = try await MediaFingerprint.read(file)
    #expect(fingerprint.isValid)
    #expect(fingerprint.frames.count == 5)
    let scores = fingerprint.frames.map { $0.score(comparedTo: fingerprint.frames[0]) }
    #expect(scores.prefix(2).allSatisfy { $0 == 99 })
    #expect(scores.suffix(3).allSatisfy { $0 < 20 })
}

@Test func motionRecoveryRequiresEveryGridAndPreservesCandidateRecall() throws {
    // Simulate cached fingerprints with controlled DCT bit flips and color deltas.
    func frame(bits: Int = 0, mean: Int = 0, peak: Int = 0, aspect: Double = 1) throws -> PhotoFingerprint {
        var grid = [Int](repeating: mean, count: 192)
        grid[0] = peak
        let json: [String: Any] = [
            "hash": (1 << bits) - 1, "colors": grid, "aspect": aspect,
            "quality": ["pixels": 100, "formatPreference": 0, "bitDepth": 8]
        ]
        return try JSONDecoder().decode(PhotoFingerprint.self, from: JSONSerialization.data(withJSONObject: json))
    }
    let base = try frame()
    let original = MediaFingerprint(frames: Array(repeating: base, count: 5), duration: 1)
    let noisy = try frame(bits: 8, mean: 1)
    let variant = MediaFingerprint(frames: [noisy, base, base, base, base], duration: 1)
    #expect(base.score(comparedTo: noisy) < 90)
    #expect(original.score(comparedTo: variant) == 90)
    #expect(variant.score(comparedTo: original) == 90)
    for last in try [frame(peak: 17), frame(mean: 4), frame(aspect: 1.05)] {
        let altered = MediaFingerprint(frames: [noisy, base, base, base, last], duration: 1)
        #expect(original.score(comparedTo: altered) == base.score(comparedTo: noisy))
    }
    for bits in 0...42 {
        let first = try frame(bits: bits)
        let other = MediaFingerprint(frames: [first, base, base, base, base], duration: 1)
        let score = original.score(comparedTo: other)
        let raw = base.score(comparedTo: first)
        if raw < 76 || raw > 90 { #expect(score == raw) }
        for threshold in 10...99 where score >= threshold {
            #expect(MediaFingerprint.motionRadius(at: threshold) >= bits)
        }
    }
}
