import Foundation
import ImageIO
import Testing
import UniformTypeIdentifiers
@testable import VoidSweepCore

@Test func resizedAndReencodedPhotosGroupBelowOneHundredAndKeepHigherResolution() throws {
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

    let exactReport = try ExactDuplicateScanner().scan(roots: [fixture.root])
    let index = try PhotoSimilarityIndex(report: exactReport)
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

@Test func sameResolutionPrefersLosslessPhotoOverANewerLossyExport() throws {
    let fixture = try ScanFixture()
    defer { fixture.cleanUp() }
    let png = fixture.root.appending(path: "photo.png")
    let jpeg = fixture.root.appending(path: "photo.jpg")
    try writePhoto(png, width: 320, height: 240, variant: 0, type: .png)
    try writePhoto(jpeg, width: 320, height: 240, variant: 0, type: .jpeg)
    try FileManager.default.setAttributes([.modificationDate: Date(timeIntervalSince1970: 100)], ofItemAtPath: png.path())
    try FileManager.default.setAttributes([.modificationDate: Date(timeIntervalSince1970: 200)], ofItemAtPath: jpeg.path())
    let exact = try ExactDuplicateScanner().scan(roots: [fixture.root])
    let index = try PhotoSimilarityIndex(report: exact)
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
