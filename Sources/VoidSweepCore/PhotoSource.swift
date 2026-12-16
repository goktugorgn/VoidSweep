import Darwin
import Foundation
import ImageIO

extension MediaFile {
    // Image I/O's URL provider can change the reported ctime on SMB just by
    // opening a photo. Read from a verified descriptor instead, keeping the
    // full snapshot checks and allowing Image I/O to request only needed bytes.
    func photoSource(options: CFDictionary) -> CGImageSource? {
        guard let provider = photoDataProvider() else { return nil }
        return CGImageSourceCreateWithDataProvider(provider, options)
    }

    func photoDataProvider() -> CGDataProvider? {
        let descriptor = url.withUnsafeFileSystemRepresentation { path in
            path.map { open($0, O_RDONLY | O_NOFOLLOW | O_NONBLOCK | O_CLOEXEC) } ?? -1
        }
        guard descriptor >= 0 else { return nil }
        let handle = FileHandle(fileDescriptor: descriptor, closeOnDealloc: true)
        guard (try? FileSnapshot(descriptor: descriptor)) == snapshot else { return nil }

        var callbacks = CGDataProviderDirectCallbacks(
            version: 0, getBytePointer: nil, releaseBytePointer: nil,
            getBytesAtPosition: { info, buffer, offset, count in
                guard let info, offset >= 0, count <= Int64.max - offset else { return 0 }
                let handle = Unmanaged<FileHandle>.fromOpaque(info).takeUnretainedValue()
                var total = 0
                while total < count {
                    let length = min(count - total, 1_048_576)
                    let n = pread(handle.fileDescriptor, buffer.advanced(by: total), length, offset + Int64(total))
                    if n < 0 && errno == EINTR { continue }
                    guard n > 0 else { break }
                    total += n
                }
                return total
            },
            releaseInfo: { info in
                if let info { Unmanaged<FileHandle>.fromOpaque(info).release() }
            }
        )
        let retained = Unmanaged.passRetained(handle)
        guard let provider = CGDataProvider(
            directInfo: retained.toOpaque(), size: byteCount, callbacks: &callbacks
        ) else {
            retained.release()
            return nil
        }
        return provider
    }
}
