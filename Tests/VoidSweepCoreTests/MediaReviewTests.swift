import AVFoundation
import Foundation
import ImageIO
import Testing
import UniformTypeIdentifiers
@testable import VoidSweepCore

@Test func automaticMarkingKeepsTheNewestInFiveThousandGroupsAndUsesStableTies() throws {
    let fixture = try ScanFixture()
    defer { fixture.cleanUp() }
    let olderFile = try fixture.write("older.png", bytes: Data([1]))
    let newerFile = try fixture.write("newer.png", bytes: Data([1]))
    try FileManager.default.setAttributes([.modificationDate: Date(timeIntervalSince1970: 1_000)], ofItemAtPath: olderFile.path())
    try FileManager.default.setAttributes([.modificationDate: Date(timeIntervalSince1970: 2_000)], ofItemAtPath: newerFile.path())
    let older = try FileSnapshot(url: olderFile)
    let newer = try FileSnapshot(url: newerFile)

    let groups = (0..<5_000).map { index in
        let files = [
            MediaFile(url: fixture.root.appending(path: "a-\(index).png"), scanRoot: fixture.root, kind: .photo, snapshot: older),
            MediaFile(url: fixture.root.appending(path: "b-\(index).png"), scanRoot: fixture.root, kind: .photo, snapshot: newer),
            MediaFile(url: fixture.root.appending(path: "c-\(index).png"), scanRoot: fixture.root, kind: .photo, snapshot: newer)
        ]
        return DuplicateGroup(id: String(index), files: files)
    }
    var review = ReviewMarks(groups: groups)
    review.markAutomatically()
    #expect(review.marked.count == 10_000)
    #expect(groups.allSatisfy {
        review.marked.contains($0.files[0].id) && review.isKeeper($0.files[1].id)
            && !review.marked.contains($0.files[1].id) && review.marked.contains($0.files[2].id)
    })

    let alternative = try #require(groups.first?.files.first?.id)
    let automaticKeeper = try #require(groups.first?.files.dropFirst().first?.id)
    review.preserve(alternative)
    #expect(review.isKeeper(alternative))
    #expect(review.marked.contains(automaticKeeper))
    #expect(review.marked.count == 10_000)

    review.unmark([automaticKeeper])
    #expect(review.isKeeper(alternative))
    review.unlock(alternative)
    #expect(!review.isKeeper(alternative))
}

@Test func readsPhotoDimensionsAndCaptureInformationFromAnUnchangedFile() async throws {
    let fixture = try ScanFixture()
    defer { fixture.cleanUp() }
    let photo = fixture.root.appending(path: "photo.jpg")
    let duplicate = fixture.root.appending(path: "duplicate.jpg")
    let context = try #require(CGContext(
        data: nil, width: 80, height: 48, bitsPerComponent: 8, bytesPerRow: 0,
        space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue
    ))
    let image = try #require(context.makeImage())
    let destination = try #require(CGImageDestinationCreateWithURL(photo as CFURL, UTType.jpeg.identifier as CFString, 1, nil))
    let properties = [
        kCGImagePropertyOrientation as String: 6,
        kCGImagePropertyExifDictionary as String: [
            kCGImagePropertyExifDateTimeOriginal as String: "2026:01:02 03:04:05",
            kCGImagePropertyExifOffsetTimeOriginal as String: "+03:00"
        ],
        kCGImagePropertyTIFFDictionary as String: [
            kCGImagePropertyTIFFModel as String: "VoidSweep Fixture"
        ]
    ] as [String: Any]
    CGImageDestinationAddImage(destination, image, properties as CFDictionary)
    #expect(CGImageDestinationFinalize(destination))
    try FileManager.default.copyItem(at: photo, to: duplicate)

    let report = try await ExactDuplicateScanner().scan(roots: [fixture.root])
    let original = try #require(report.groups.first?.files.first { $0.id == photo })
    let details = try #require(await MediaDetails.read(from: original))
    #expect(details.resolution?.width == 48)
    #expect(details.resolution?.height == 80)
    #expect(details.camera == "VoidSweep Fixture")
    #expect(details.capturedAt == Date(timeIntervalSince1970: 1_767_312_245))

    try Data([1]).write(to: photo, options: .atomic)
    #expect(await MediaDetails.read(from: original) == nil)
}

@Test func photoProviderKeepsReadingTheVerifiedFileAfterPathReplacement() throws {
    let fixture = try ScanFixture()
    defer { fixture.cleanUp() }
    var bytes = Data(repeating: 12, count: 1_048_576)
    bytes.append(contentsOf: [34, 56, 78])
    let url = try fixture.write("original.png", bytes: bytes)
    let file = MediaFile(url: url, scanRoot: fixture.root, kind: .photo, snapshot: try FileSnapshot(url: url))
    let provider = try #require(file.photoDataProvider())
    try Data(repeating: 0, count: bytes.count).write(to: url, options: .atomic)
    let read = try #require(provider.data)
    #expect((read as Data) == bytes)
    #expect(file.photoDataProvider() == nil)
    #expect(throws: (any Error).self) { try PhotoFingerprint.read(file) }
}

@Test func photoProviderRejectsSymlinksEvenWhenTheirTargetMatchesTheSnapshot() throws {
    let fixture = try ScanFixture()
    defer { fixture.cleanUp() }
    let target = try fixture.write("target.jpg", bytes: Data([1]))
    let url = fixture.root.appending(path: "link.jpg")
    try FileManager.default.createSymbolicLink(at: url, withDestinationURL: target)
    let file = MediaFile(url: url, scanRoot: fixture.root, kind: .photo, snapshot: try FileSnapshot(url: target))
    #expect(file.photoDataProvider() == nil)
}

@Test func readsRotatedVideoDimensionsDurationFrameRateAndCodec() async throws {
    let fixture = try ScanFixture()
    defer { fixture.cleanUp() }
    let movie = fixture.root.appending(path: "sample.mov")
    let writer = try AVAssetWriter(outputURL: movie, fileType: .mov)
    // Pass JPEG samples through so the test does not depend on a video encoder.
    let jpeg = fixture.root.appending(path: "frame.jpg")
    try writePhoto(jpeg, width: 160, height: 96, variant: 0, type: .jpeg)
    let data = try Data(contentsOf: jpeg)
    let format = try CMVideoFormatDescription(videoCodecType: .jpeg, width: 160, height: 96)
    let input = AVAssetWriterInput(mediaType: .video, outputSettings: nil, sourceFormatHint: format)
    input.transform = CGAffineTransform(rotationAngle: .pi / 2)
    let receiver = writer.inputReceiver(for: input)
    try writer.start()
    writer.startSession(atSourceTime: .zero)
    for index in 0..<4 {
        let timing = CMSampleTimingInfo(
            duration: CMTime(value: 1, timescale: 4),
            presentationTimeStamp: CMTime(value: Int64(index), timescale: 4), decodeTimeStamp: .invalid
        )
        let sample = CMReadySampleBuffer(
            dataBuffer: CMReadOnlyDataBlockBuffer(data), formatDescription: format,
            sampleProperties: [.init(size: data.count, timing: timing)]
        )
        try await receiver.append(.init(sample))
    }
    writer.endSession(atSourceTime: CMTime(value: 1, timescale: 1))
    receiver.finish()
    await writer.finishWriting()
    try #require(writer.status == .completed)
    try FileManager.default.copyItem(at: movie, to: fixture.root.appending(path: "copy.mov"))
    let report = try await ExactDuplicateScanner().scan(roots: [fixture.root])
    let video = try #require(report.groups.first?.files.first)
    let details = try #require(await MediaDetails.read(from: video))
    #expect(details.resolution?.width == 96)
    #expect(details.resolution?.height == 160)
    #expect(details.duration == 1)
    #expect(details.frameRate == 4)
    #expect(details.codec == "jpeg")
}
