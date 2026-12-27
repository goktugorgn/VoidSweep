import AppKit
import SwiftUI
import VoidSweepCore

struct MediaInspector: View {
    let file: MediaFile
    let model: SweepModel

    @ViewState private var details: MediaDetails?
    @ViewState private var isLoading = true

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 12) {
                ThumbnailView(file: file, pixelSize: 600, cornerRadius: 9, placeholderSize: 30)
                    .frame(height: 190)
                    .help("Büyük önizleme için boşluk tuşuna bas")
                Text(file.name)
                    .font(.title3.weight(.semibold))
                    .textSelection(.enabled)
                properties
                if isLoading {
                    ProgressView("Teknik bilgiler okunuyor…")
                        .controlSize(.small)
                } else if details == nil {
                    Text("Teknik bilgiler bu dosyadan okunamadı.")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                Text(file.url.deletingLastPathComponent().path(percentEncoded: false))
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .textSelection(.enabled)
                    .lineLimit(4)
                    .truncationMode(.middle)

                Divider()
                Text(matchExplanation)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                if model.review.locked.contains(file.id) {
                    Label("Kopya kilitli", systemImage: "lock.fill")
                        .foregroundStyle(.green)
                    Button("Kilidi Kaldır") { model.unlock(file.id) }
                        .disabled(model.isBusy)
                } else {
                    if model.review.isKeeper(file.id) {
                        Label("Bu kopya korunacak", systemImage: "checkmark.shield")
                            .foregroundStyle(.green)
                    }
                    Button("Bu Kopyayı Koru", systemImage: "lock") {
                        model.preserve(file.id)
                    }
                    .disabled(model.isBusy)
                    .help("Bu kopyayı kilitler ve gruptaki diğer kilitsiz kopyaları işaretler.")
                }
                Button("Finder’da Göster", systemImage: "arrow.up.forward.app") {
                    NSWorkspace.shared.activateFileViewerSelecting([file.url])
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.bottom, 8)
        }
        .task(id: file.id) {
            details = nil
            isLoading = true
            let loadedDetails = await model.details(for: file)
            guard !Task.isCancelled else { return }
            details = loadedDetails
            isLoading = false
        }
    }

    private var matchExplanation: String {
        switch model.review.group(for: file.id)?.match {
        case .motion:
            return "Otomatik seçim yüksek çözünürlüğü önceliklendirir. Beş kare karşılaştırıldı. Ses ve diğer sahneler farklı olabilir."
        case .similar:
            return "Otomatik seçim piksel sayısını, ardından biçim ve bit derinliğini değerlendirir."
        default:
            return "Birebir kopyalar aynı çözünürlüğe ve gömülü bilgilere sahiptir."
        }
    }

    private var properties: some View {
        VStack(alignment: .leading, spacing: 7) {
            detail("Tür", file.kind == .photo ? "Fotoğraf" : "Video")
            detail("Biçim", details?.format ?? file.filenameFormat)
            if let resolution = details?.resolution {
                detail("Çözünürlük", "\(resolution.width.formatted(.number.grouping(.never))) × \(resolution.height.formatted(.number.grouping(.never))) px")
            }
            detail("Dosya Boyutu", file.byteCount.formatted(.byteCount(style: .file)))
            detail("Değiştirilme", file.modificationDate.formatted(date: .abbreviated, time: .shortened))
            if let capturedAt = details?.capturedAt {
                detail("Çekim Tarihi", capturedAt.formatted(date: .abbreviated, time: .shortened))
            }
            if let camera = details?.camera {
                detail("Kamera", camera)
            }
            if let duration = details?.duration {
                let formatted = duration < 60
                    ? "\(duration.formatted(.number.precision(.fractionLength(1)))) sn"
                    : Duration.seconds(duration).formatted(.time(pattern: .hourMinuteSecond))
                detail("Süre", formatted)
            }
            if let frameRate = details?.frameRate {
                detail("Kare Hızı", "\(frameRate.formatted(.number.precision(.fractionLength(0...2)))) fps")
            }
            if let codec = details?.codec, !codec.isEmpty {
                detail("Video Kodeği", codec)
            }
        }
        .font(.callout)
    }

    private func detail(_ label: String, _ value: String) -> some View {
        LabeledContent {
            Text(value)
                .multilineTextAlignment(.trailing)
                .textSelection(.enabled)
        } label: {
            Text(label)
                .foregroundStyle(.secondary)
        }
    }
}
