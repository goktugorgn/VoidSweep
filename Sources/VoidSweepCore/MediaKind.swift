import UniformTypeIdentifiers

public enum MediaKind: Hashable, Sendable {
    case photo
    case video

    // Keep common formats available when Launch Services cannot resolve a type.
    private static let photoExtensions: Set<String> = [
        "avif", "bmp", "gif", "heic", "heics", "heif", "hif", "ico", "j2c", "j2k",
        "jp2", "jpe", "jpeg", "jpg", "jxl", "png", "psd", "tif", "tiff", "webp",
        "3fr", "arw", "cr2", "cr3", "dcr", "dng", "erf", "fff", "iiq", "kdc",
        "mef", "mos", "mrw", "nef", "nrw", "orf", "pef", "raf", "raw", "rw2", "rwl",
        "sr2", "srf", "srw", "x3f"
    ]

    private static let videoExtensions: Set<String> = [
        "3g2", "3gp", "asf", "avi", "dv", "flv", "m2ts", "m4v", "mkv", "mov",
        "mp4", "mpeg", "mpg", "mts", "ogv", "vob", "webm", "wmv"
    ]

    static func detect(fileExtension: String) -> Self? {
        let suffix = fileExtension.lowercased()
        guard !suffix.isEmpty else { return nil }
        if photoExtensions.contains(suffix) { return .photo }
        if videoExtensions.contains(suffix) { return .video }
        guard let type = UTType(filenameExtension: suffix) else { return nil }
        if type.conforms(to: .image) { return .photo }
        if type.conforms(to: .movie) { return .video }
        return nil
    }
}
