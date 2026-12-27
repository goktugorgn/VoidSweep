import AVFoundation
import ImageIO
import UniformTypeIdentifiers

/// Five time-aligned samples. A still never matches a moving sequence.
struct MediaFingerprint: Codable, Sendable {
    private static let positions = [0.1, 0.3, 0.5, 0.7, 0.9]
    let frames: [PhotoFingerprint]
    let duration: Double?

    var isMotion: Bool { duration != nil }
    var quality: PhotoQuality { frames[0].quality }
    var hash: UInt64 { frames[0].hash }
    var isValid: Bool {
        frames.count == (isMotion ? Self.positions.count : 1)
            && frames.allSatisfy(\.isValid) && (duration.map { $0 > 0 && $0.isFinite } ?? true)
    }

    private static let recoveryLimit = 90
    private static let recoveryFloor = 76
    private static let recoveryPoints = 10

    static func motionRadius(at threshold: Int) -> Int {
        let minimum = threshold > recoveryLimit ? threshold
            : min(threshold, max(recoveryFloor, threshold - recoveryPoints))
        return PhotoFingerprint.maximumHashDistance(at: minimum)
    }

    func score(comparedTo other: Self) -> Int {
        guard frames.count == other.frames.count else { return 0 }
        if let duration, let second = other.duration {
            guard abs(duration - second) <= max(0.15, 0.08 * max(duration, second)) else { return 0 }
        }
        var score = 99
        for i in frames.indices {
            score = min(score, frames[i].score(comparedTo: other.frames[i]))
        }
        // Compression can flip DCT bits. Require corroboration at every sample,
        // including the weakest frame, and leave strict thresholds unchanged.
        guard isMotion, (Self.recoveryFloor..<Self.recoveryLimit).contains(score),
              frames.indices.allSatisfy({ frames[$0].hasCloseColorGrid(to: other.frames[$0]) })
        else { return score }
        return min(Self.recoveryLimit, score + Self.recoveryPoints)
    }

    static func read(_ file: MediaFile) async throws -> Self {
        try Task.checkCancellation()
        if file.kind == .photo && file.filenameFormat != "GIF" && file.filenameFormat != "WEBP" {
            let frame = try autoreleasepool { try PhotoFingerprint.read(file) }
            return Self(frames: [frame], duration: nil)
        }
        guard try FileSnapshot(url: file.url) == file.snapshot else { throw FingerprintError.changed }
        let result: Self
        if file.kind == .video {
            result = try await video(file)
        } else {
            result = try autoreleasepool { try animatedImage(file) }
        }
        guard try FileSnapshot(url: file.url) == file.snapshot else { throw FingerprintError.changed }
        return result
    }

    private static func animatedImage(_ file: MediaFile) throws -> Self {
        let options = [kCGImageSourceShouldCache as String: false] as CFDictionary
        guard let source = file.photoSource(options: options) else { throw FingerprintError.unreadable }
        let count = CGImageSourceGetCount(source)
        guard count > 0 else { throw FingerprintError.unreadable }
        if count == 1 { return Self(frames: [try PhotoFingerprint.frame(source, index: 0)], duration: nil) }

        let webP = CGImageSourceGetType(source) == UTType.webP.identifier as CFString
        let dictionary = webP ? kCGImagePropertyWebPDictionary : kCGImagePropertyGIFDictionary
        let unclamped = webP ? kCGImagePropertyWebPUnclampedDelayTime : kCGImagePropertyGIFUnclampedDelayTime
        let delayKey = webP ? kCGImagePropertyWebPDelayTime : kCGImagePropertyGIFDelayTime
        var ends = [Double]()
        var total = 0.0
        for index in 0..<count {
            try Task.checkCancellation()
            let delay = autoreleasepool { () -> Double in
                let properties = CGImageSourceCopyPropertiesAtIndex(source, index, options) as? [String: Any]
                let timing = properties?[dictionary as String] as? [String: Any]
                return timing?[unclamped as String] as? Double
                    ?? timing?[delayKey as String] as? Double ?? 0.1
            }
            total += delay.isFinite && delay > 0 ? delay : 0.1
            ends.append(total)
        }
        var index = 0
        var lastIndex: Int?
        var samples: [PhotoFingerprint] = []
        for position in positions {
            try Task.checkCancellation()
            while index + 1 < count && ends[index] <= position * total { index += 1 }
            // A long frame can span several sample times. Keep all five scores.
            if lastIndex == index, let previous = samples.last {
                samples.append(previous)
            } else {
                samples.append(try PhotoFingerprint.frame(source, index: index))
                lastIndex = index
            }
        }
        return Self(frames: samples, duration: total)
    }

    private static func video(_ file: MediaFile) async throws -> Self {
        let asset = AVURLAsset(url: file.url)
        let duration = try await asset.load(.duration).seconds
        guard duration.isFinite, duration > 0,
              let track = try await asset.loadTracks(withMediaType: .video).first else {
            throw FingerprintError.unreadable
        }
        let size = try await track.load(.naturalSize)
        let quality = PhotoQuality(pixels: UInt64(exactly: size.width * size.height) ?? 0,
                                   formatPreference: 0, bitDepth: 0)
        let generator = AVAssetImageGenerator(asset: asset)
        generator.appliesPreferredTrackTransform = true
        generator.maximumSize = CGSize(width: 128, height: 128)
        let tolerance = CMTime(seconds: min(0.1, duration / 20), preferredTimescale: 60000)
        generator.requestedTimeToleranceBefore = tolerance
        generator.requestedTimeToleranceAfter = tolerance
        var frames: [PhotoFingerprint] = []
        for position in positions {
            try Task.checkCancellation()
            let time = CMTime(seconds: duration * position, preferredTimescale: 60000)
            let sample = try await generator.image(at: time)
            frames.append(try autoreleasepool { try PhotoFingerprint.frame(sample.image, quality: quality) })
        }
        return Self(frames: frames, duration: duration)
    }
}
