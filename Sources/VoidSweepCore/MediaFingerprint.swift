import AVFoundation
import ImageIO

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

    func score(comparedTo other: Self) -> Int {
        guard frames.count == other.frames.count else { return 0 }
        if let duration, let second = other.duration {
            guard abs(duration - second) <= max(0.15, 0.08 * max(duration, second)) else { return 0 }
        }
        var score = 99
        for i in frames.indices {
            score = min(score, frames[i].score(comparedTo: other.frames[i]))
        }
        return score
    }

    static func read(_ file: MediaFile) async throws -> Self {
        try Task.checkCancellation()
        if file.kind == .photo && file.filenameFormat != "GIF" {
            let frame = try autoreleasepool { try PhotoFingerprint.read(file) }
            return Self(frames: [frame], duration: nil)
        }
        guard try FileSnapshot(url: file.url) == file.snapshot else { throw FingerprintError.changed }
        let result: Self
        if file.kind == .video {
            result = try await video(file)
        } else {
            result = try autoreleasepool { try gif(file) }
        }
        guard try FileSnapshot(url: file.url) == file.snapshot else { throw FingerprintError.changed }
        return result
    }

    private static func gif(_ file: MediaFile) throws -> Self {
        let options = [kCGImageSourceShouldCache as String: false] as CFDictionary
        guard let source = file.photoSource(options: options) else { throw FingerprintError.unreadable }
        let count = CGImageSourceGetCount(source)
        guard count > 0 else { throw FingerprintError.unreadable }
        if count == 1 { return Self(frames: [try PhotoFingerprint.frame(source, index: 0)], duration: nil) }

        var ends = [Double]()
        var total = 0.0
        for index in 0..<count {
            try Task.checkCancellation()
            let delay = autoreleasepool { () -> Double in
                let properties = CGImageSourceCopyPropertiesAtIndex(source, index, options) as? [String: Any]
                let gif = properties?[kCGImagePropertyGIFDictionary as String] as? [String: Any]
                return gif?[kCGImagePropertyGIFUnclampedDelayTime as String] as? Double
                    ?? gif?[kCGImagePropertyGIFDelayTime as String] as? Double ?? 0.1
            }
            total += delay.isFinite && delay > 0 ? delay : 0.1
            ends.append(total)
        }
        var index = 0
        let samples = try positions.map { position in
            try Task.checkCancellation()
            while index + 1 < count && ends[index] <= position * total { index += 1 }
            return try PhotoFingerprint.frame(source, index: index)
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
