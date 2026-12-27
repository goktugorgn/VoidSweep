import Accelerate
import Foundation
import ImageIO
import UniformTypeIdentifiers

struct PhotoFingerprint: Sendable, Codable {
    let hash: UInt64
    private let colors: [UInt8]
    private let aspect: Double
    let quality: PhotoQuality

    static func read(_ file: MediaFile) throws -> Self {
        try Task.checkCancellation()
        guard try FileSnapshot(url: file.url) == file.snapshot else { throw FingerprintError.changed }
        let options = [kCGImageSourceShouldCache as String: false] as CFDictionary
        guard let source = file.photoSource(options: options) else {
            throw FingerprintError.unreadable
        }
        let index = CGImageSourceGetPrimaryImageIndex(source)
        let fingerprint = try frame(source, index: index)
        guard try FileSnapshot(url: file.url) == file.snapshot else { throw FingerprintError.changed }
        return fingerprint
    }

    static func frame(_ source: CGImageSource, index: Int) throws -> Self {
        let options = [kCGImageSourceShouldCache as String: false] as CFDictionary
        let thumbnailOptions = [
            kCGImageSourceCreateThumbnailFromImageAlways as String: true,
            kCGImageSourceCreateThumbnailWithTransform as String: true,
            kCGImageSourceThumbnailMaxPixelSize as String: 128,
            kCGImageSourceShouldCacheImmediately as String: true
        ] as CFDictionary
        guard let image = CGImageSourceCreateThumbnailAtIndex(source, index, thumbnailOptions) else {
            throw FingerprintError.unreadable
        }
        let properties = CGImageSourceCopyPropertiesAtIndex(source, index, options) as? [String: Any]
        let width = properties?[kCGImagePropertyPixelWidth as String] as? UInt64 ?? UInt64(image.width)
        let height = properties?[kCGImagePropertyPixelHeight as String] as? UInt64 ?? UInt64(image.height)
        let (pixels, overflow) = width.multipliedReportingOverflow(by: height)
        let depth = properties?[kCGImagePropertyDepth as String] as? Int ?? 0
        let type = CGImageSourceGetType(source).flatMap { UTType($0 as String) }
        let quality = PhotoQuality(
            pixels: overflow ? 0 : pixels, formatPreference: formatPreference(type, properties: properties),
            bitDepth: depth
        )

        return try frame(image, quality: quality)
    }

    static func frame(_ image: CGImage, quality: PhotoQuality) throws -> Self {
        let bitmap = try normalizedBitmap(image)
        return Self(hash: perceptualHash(bitmap), colors: colorGrid(bitmap),
                    aspect: Double(image.width) / Double(image.height), quality: quality)
    }

    var isValid: Bool { colors.count == 192 && aspect.isFinite && aspect > 0 && hash >> 63 == 0 }

    // An application-defined score. Reserve 100 for the independent byte comparison.
    func score(comparedTo other: Self) -> Int {
        guard abs(log(aspect / other.aspect)) <= 0.18 else { return 0 }
        let distance = (hash ^ other.hash).nonzeroBitCount
        var colorDifference = 0
        for index in colors.indices {
            colorDifference += abs(Int(colors[index]) - Int(other.colors[index]))
        }

        let structureLoss = 1.35 * Double(distance) / 63
        let colorLoss = 1.15 * Double(colorDifference) / Double(colors.count * 255)
        return min(99, max(0, Int((100 * (1 - structureLoss - colorLoss)).rounded(.down))))
    }

    // Check local differences as well as the mean so a changed region cannot hide
    // behind an otherwise identical background.
    func hasCloseColorGrid(to other: Self) -> Bool {
        guard abs(log(aspect / other.aspect)) <= 0.03 else { return false }
        var total = 0
        for i in colors.indices {
            let delta = abs(Int(colors[i]) - Int(other.colors[i]))
            guard delta <= 16 else { return false }
            total += delta
        }
        return total <= colors.count * 3
    }

    static func maximumHashDistance(at threshold: Int) -> Int {
        min(63, (100 - threshold) * 63 / 135)
    }

    private static let size = 32
    private static let frequencies = 8
    private static let cosine = (0..<frequencies).map { frequency in
        (0..<size).map { position in
            cos(Double.pi * (Double(position) + 0.5) * Double(frequency) / Double(size))
        }
    }

    private static func normalizedBitmap(_ image: CGImage) throws -> [UInt8] {
        var bytes = [UInt8](repeating: 0, count: size * size * 4)
        let drew = bytes.withUnsafeMutableBytes { buffer -> Bool in
            guard let colorSpace = CGColorSpace(name: CGColorSpace.sRGB),
                  let context = CGContext(
                    data: buffer.baseAddress, width: size, height: size, bitsPerComponent: 8,
                    bytesPerRow: size * 4, space: colorSpace,
                    bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue | CGBitmapInfo.byteOrder32Big.rawValue
                  ) else { return false }
            let bounds = CGRect(x: 0, y: 0, width: size, height: size)
            context.setFillColor(red: 1, green: 1, blue: 1, alpha: 1)
            context.fill(bounds)
            context.interpolationQuality = .high
            context.draw(image, in: bounds)
            return true
        }
        guard drew else { throw FingerprintError.unreadable }
        return bytes
    }

    private static let basis = cosine.flatMap { $0 }
    private static let transposedBasis = (0..<size).flatMap { column in cosine.map { $0[column] } }

    private static func perceptualHash(_ pixels: [UInt8]) -> UInt64 {
        let n = vDSP_Length(size), k = vDSP_Length(frequencies)
        var light = [Double](repeating: 0, count: size * size)
        for i in light.indices {
            let p = i * 4
            light[i] = 0.2126 * Double(pixels[p]) + 0.7152 * Double(pixels[p + 1]) + 0.0722 * Double(pixels[p + 2])
        }
        // Low-frequency 2D cosine transform using Accelerate's native matrix kernels.
        var rows = [Double](repeating: 0, count: size * frequencies)
        var spectrum = [Double](repeating: 0, count: frequencies * frequencies)
        vDSP_mmulD(light, 1, transposedBasis, 1, &rows, 1, n, k, n)
        vDSP_mmulD(basis, 1, rows, 1, &spectrum, 1, k, k, n)
        let coefficients = spectrum.dropFirst().map { Int(($0 / Double(size * size) * 4).rounded()) }
        let median = coefficients.sorted()[coefficients.count / 2]
        return coefficients.enumerated().reduce(0) { bits, pair in
            pair.element > median ? bits | (UInt64(1) << pair.offset) : bits
        }
    }

    private static func colorGrid(_ pixels: [UInt8]) -> [UInt8] {
        let cell = 4
        var colors: [UInt8] = []
        for row in stride(from: 0, to: size, by: cell) {
            for column in stride(from: 0, to: size, by: cell) {
                for channel in 0..<3 {
                    var total = 0
                    for y in row..<(row + cell) {
                        for x in column..<(column + cell) {
                            total += Int(pixels[(y * size + x) * 4 + channel])
                        }
                    }
                    colors.append(UInt8(total / (cell * cell)))
                }
            }
        }
        return colors
    }

    private static func formatPreference(_ type: UTType?, properties: [String: Any]?) -> Int {
        guard let type else { return 0 }
        if type.conforms(to: .rawImage) { return 2 }
        if type.conforms(to: .png) || type.conforms(to: .bmp) { return 1 }
        if type.conforms(to: .tiff),
           let tiff = properties?[kCGImagePropertyTIFFDictionary as String] as? [String: Any],
           let compression = tiff[kCGImagePropertyTIFFCompression as String] as? Int,
           [1, 5, 8, 32_773, 32_946].contains(compression) { return 1 }
        return 0
    }
}

enum FingerprintError: LocalizedError {
    case unreadable
    case changed

    var errorDescription: String? {
        switch self {
        case .unreadable: "Görsel karşılaştırma için medya okunamadı."
        case .changed: "Dosya tarama sırasında değişti. Yeniden tarayın."
        }
    }
}
