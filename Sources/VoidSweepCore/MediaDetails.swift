import AVFoundation
import ImageIO
import UniformTypeIdentifiers

public struct MediaDetails: Sendable {
    public struct Resolution: Sendable, Equatable {
        public let width: Int
        public let height: Int

        fileprivate init?(width: Double, height: Double) {
            guard let width = Int(exactly: width.rounded()),
                  let height = Int(exactly: height.rounded()),
                  width > 0, height > 0 else { return nil }
            self.width = width
            self.height = height
        }
    }

    public let format: String
    public let resolution: Resolution?
    public let capturedAt: Date?
    public let camera: String?
    public let duration: Double?
    public let frameRate: Float?
    public let codec: String?

    @concurrent
    public static func read(from file: MediaFile) async -> Self? {
        guard !Task.isCancelled, (try? FileSnapshot(url: file.url)) == file.snapshot else { return nil }
        let details: Self?
        switch file.kind {
        case .photo: details = readPhoto(file)
        case .video: details = await readVideo(file)
        }
        guard !Task.isCancelled, (try? FileSnapshot(url: file.url)) == file.snapshot else { return nil }
        return details
    }

    private static func readPhoto(_ file: MediaFile) -> Self? {
        let options = [kCGImageSourceShouldCache as String: false] as CFDictionary
        guard let source = CGImageSourceCreateWithURL(file.url as CFURL, options),
              let properties = CGImageSourceCopyPropertiesAtIndex(
                source, CGImageSourceGetPrimaryImageIndex(source), options
              ) as? [String: Any] else { return nil }

        let width = properties[kCGImagePropertyPixelWidth as String] as? Double ?? 0
        let height = properties[kCGImagePropertyPixelHeight as String] as? Double ?? 0
        let orientation = properties[kCGImagePropertyOrientation as String] as? Int ?? 1
        let dimensions = (5...8).contains(orientation)
            ? Resolution(width: height, height: width)
            : Resolution(width: width, height: height)

        let exif = properties[kCGImagePropertyExifDictionary as String] as? [String: Any]
        let tiff = properties[kCGImagePropertyTIFFDictionary as String] as? [String: Any]
        let camera = [tiff?[kCGImagePropertyTIFFModel as String], tiff?[kCGImagePropertyTIFFMake as String]]
            .compactMap { $0 as? String }
            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
            .first { !$0.isEmpty }
        let imageType = CGImageSourceGetType(source).flatMap { UTType($0 as String)?.preferredFilenameExtension }
        return Self(
            format: imageType?.uppercased() ?? file.filenameFormat,
            resolution: dimensions, capturedAt: exifDate(exif), camera: camera,
            duration: nil, frameRate: nil, codec: nil
        )
    }

    private static func exifDate(_ exif: [String: Any]?) -> Date? {
        guard let value = exif?[kCGImagePropertyExifDateTimeOriginal as String] as? String else { return nil }
        let offset = exif?[kCGImagePropertyExifOffsetTimeOriginal as String] as? String
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.dateFormat = offset == nil ? "yyyy:MM:dd HH:mm:ss" : "yyyy:MM:dd HH:mm:ssXXXXX"
        return formatter.date(from: value + (offset ?? ""))
    }

    private static func readVideo(_ file: MediaFile) async -> Self? {
        let asset = AVURLAsset(url: file.url)
        guard let track = try? await asset.loadTracks(withMediaType: .video).first else { return nil }

        var dimensions: Resolution?
        if let (size, transform) = try? await track.load(.naturalSize, .preferredTransform) {
            let oriented = CGRect(origin: .zero, size: size).applying(transform).standardized
            dimensions = Resolution(width: oriented.width, height: oriented.height)
        }
        let duration = (try? await asset.load(.duration))?.seconds
        let frameRate = try? await track.load(.nominalFrameRate)
        let format = try? await track.load(.formatDescriptions).first
        let creationItem = try? await asset.load(.creationDate)
        let capturedAt = try? await creationItem?.load(.dateValue)
        return Self(
            format: file.filenameFormat, resolution: dimensions, capturedAt: capturedAt, camera: nil,
            duration: duration.flatMap { $0.isFinite && $0 >= 0 ? $0 : nil },
            frameRate: frameRate.flatMap { $0.isFinite && $0 > 0 ? $0 : nil },
            codec: format.map { codecName(CMFormatDescriptionGetMediaSubType($0)) }
        )
    }

    private static func codecName(_ code: FourCharCode) -> String {
        let components = [24, 16, 8, 0].map { UInt8(truncatingIfNeeded: code >> $0) }
        let fourCC = String(decoding: components, as: UTF8.self).trimmingCharacters(in: .whitespaces)
        switch fourCC {
        case "avc1": return "H.264"
        case "hvc1", "hev1": return "HEVC"
        case "av01": return "AV1"
        case "vp09": return "VP9"
        case "apch", "apcn", "apcs", "apco", "ap4h", "ap4x": return "Apple ProRes"
        default: return fourCC
        }
    }
}
