import AppKit
import QuickLookThumbnailing
import SwiftUI
import VoidSweepCore

struct ThumbnailView: View {
    let file: MediaFile
    let pixelSize: Int
    var cornerRadius: CGFloat = 6
    var placeholderSize: CGFloat = 14
    @ViewState private var image: NSImage?
    @ViewState private var unavailable = false
    @Environment(\.displayScale) private var scale

    var body: some View {
        Color.secondary.opacity(0.09)
            .overlay {
                if let image {
                    Image(nsImage: image)
                        .resizable()
                        .scaledToFit()
                } else {
                    Image(systemName: file.kind == .photo ? "photo" : "film")
                        .font(.system(size: placeholderSize))
                        .foregroundStyle(.tertiary)
                }
            }
            .clipShape(.rect(cornerRadius: cornerRadius))
            .accessibilityLabel(unavailable ? "Önizleme oluşturulamadı" : "Dosya önizlemesi")
            .task(id: requestKey) {
                image = nil
                unavailable = false
                let key = requestKey as NSString

                if let cached = ThumbnailCache.images.object(forKey: key) {
                    image = cached
                    return
                }

                let request = QLThumbnailGenerator.Request(
                    fileAt: file.url, size: CGSize(width: pixelSize, height: pixelSize),
                    scale: scale, representationTypes: [.thumbnail]
                )
                let generator = QLThumbnailGenerator.shared
                do {
                    let representation = try await withTaskCancellationHandler {
                        try await generator.generateBestRepresentation(for: request)
                    } onCancel: {
                        generator.cancel(request)
                    }
                    try Task.checkCancellation()
                    let thumbnail = representation.nsImage
                    let bitmap = representation.cgImage
                    ThumbnailCache.images.setObject(thumbnail, forKey: key, cost: bitmap.bytesPerRow * bitmap.height)
                    image = thumbnail
                } catch {
                    if !Task.isCancelled { unavailable = true }
                }
            }
    }

    private var requestKey: String {
        "\(pixelSize):\(scale):\(file.byteCount):\(file.modificationDate.timeIntervalSince1970):\(file.url.absoluteString)"
    }
}

@MainActor
private enum ThumbnailCache {
    static let images: NSCache<NSString, NSImage> = {
        let cache = NSCache<NSString, NSImage>()
        let mib = 1_024 * 1_024
        cache.totalCostLimit = min(192 * mib, max(32 * mib, Int(ProcessInfo.processInfo.physicalMemory / 256)))
        return cache
    }()
}
