import AppKit
import QuickLook
import SwiftUI
import VoidSweepCore

struct SweepWindow: View {
    @ViewState private var model = SweepModel()
    @ViewState private var quickLookURL: URL?
    @ViewState private var showsIssues = false

    var body: some View {
        HSplitView {
            sidebar
                .frame(minWidth: 180, idealWidth: 214, maxWidth: 320)

            results
                .frame(minWidth: 340, maxWidth: .infinity, maxHeight: .infinity)
                .layoutPriority(1)

            inspector
                .frame(minWidth: 240, idealWidth: 300, maxWidth: 500, maxHeight: .infinity)
        }
        .toolbar {
            ToolbarItem(placement: .navigation) {
                Button("Klasör Ekle", systemImage: "folder.badge.plus", action: model.chooseFolders)
                    .keyboardShortcut("o", modifiers: .command)
                    .disabled(model.isScanning)
            }
            ToolbarItemGroup {
                Button("Quick Look", systemImage: "eye") {
                    quickLookURL = model.focusedFile?.url
                }
                .keyboardShortcut(.space, modifiers: [])
                .disabled(model.focusedFile == nil)

                if model.isScanning {
                    Button("İptal Et", role: .cancel, action: model.cancelScan)
                        .disabled(model.isCancelling)
                } else {
                    Button("Tara", systemImage: "magnifyingglass", action: model.startScan)
                        .keyboardShortcut(.return, modifiers: .command)
                        .disabled(!model.canStart)
                }
            }
        }
        .quickLookPreview($quickLookURL)
        .sheet(isPresented: $showsIssues) {
            if let report = model.report {
                issueSheet(report)
            }
        }
    }

    private var sidebar: some View {
        List {
            Section("Klasörler") {
                ForEach(model.sources, id: \.self) { source in
                    HStack(spacing: 8) {
                        Image(systemName: "folder")
                            .foregroundStyle(.tint)
                            .accessibilityHidden(true)
                        VStack(alignment: .leading, spacing: 3) {
                            Text(source.lastPathComponent.isEmpty ? source.path() : source.lastPathComponent)
                                .lineLimit(1)
                            Text(source.deletingLastPathComponent().path(percentEncoded: false))
                                .font(.caption)
                                .foregroundStyle(.secondary)
                                .lineLimit(1)
                                .truncationMode(.middle)
                        }
                        Spacer(minLength: 0)
                        Button {
                            model.removeSource(source)
                        } label: {
                            Image(systemName: "minus.circle")
                                .foregroundStyle(.secondary)
                        }
                        .buttonStyle(.borderless)
                        .disabled(model.isScanning)
                        .help("Klasörü listeden çıkar")
                        .accessibilityLabel("Klasörü listeden çıkar")
                    }
                    .padding(.vertical, 4)
                    .help(source.path(percentEncoded: false))
                }

                Button("Klasör Ekle", systemImage: "plus", action: model.chooseFolders)
                    .buttonStyle(.borderless)
                    .disabled(model.isScanning)
                    .padding(.vertical, 4)
            }
        }
        .listStyle(.sidebar)
    }

    @ViewBuilder
    private var results: some View {
        if model.isScanning {
            scanningView
        } else if let report = model.report {
            VStack(spacing: 0) {
                if report.groups.isEmpty {
                    ContentUnavailableView(
                        report.issueCount == 0 ? "Birebir kopya bulunamadı" : "Okunabilen dosyalarda kopya bulunamadı",
                        systemImage: "checkmark.circle",
                        description: Text("\(report.photoCount.formatted()) fotoğraf tarandı.")
                    )
                    .frame(maxHeight: .infinity)
                } else {
                    resultList(report)
                }
                Divider()
                summary(report)
            }
        } else {
            ContentUnavailableView {
                Label(
                    model.sources.isEmpty ? "Bir fotoğraf klasörü ekle" : "Klasörler taramaya hazır",
                    systemImage: model.sources.isEmpty ? "photo.on.rectangle.angled" : "magnifyingglass"
                )
            } description: {
                if let status = model.status {
                    Text(status)
                } else {
                    Text(model.sources.isEmpty
                         ? "Mac’teki veya Finder’a bağlı bir ağ paylaşımındaki klasörü seç."
                         : "Seçilen klasörler ve alt klasörleri taranacak.")
                }
            } actions: {
                if model.sources.isEmpty {
                    Button("Klasör Ekle", action: model.chooseFolders)
                } else {
                    Button("Tara", action: model.startScan)
                }
            }
        }
    }

    private var scanningView: some View {
        VStack(alignment: .leading, spacing: 10) {
            if model.isCancelling {
                ProgressView()
                    .controlSize(.small)
                Text("Tarama durduruluyor…")
            } else if let progress = model.progress, progress.phase == .comparing, progress.candidateCount > 0 {
                ProgressView(value: Double(progress.comparedCount), total: Double(progress.candidateCount)) {
                    Text("Aynı boyuttaki dosyalar karşılaştırılıyor")
                } currentValueLabel: {
                    Text("\(progress.comparedCount.formatted()) / \(progress.candidateCount.formatted())")
                        .monospacedDigit()
                }
            } else {
                ProgressView {
                    Text("Fotoğraflar aranıyor")
                }
                Text("\((model.progress?.photoCount ?? 0).formatted()) fotoğraf bulundu")
                    .foregroundStyle(.secondary)
                    .monospacedDigit()
            }
        }
        .frame(maxWidth: 300)
        .padding(28)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private func resultList(_ report: ScanReport) -> some View {
        @Bindable var model = model
        return List(selection: $model.selection) {
            ForEach(report.groups) { group in
                Section {
                    ForEach(group.files) { file in
                        resultRow(file)
                            .tag(file.id)
                    }
                } header: {
                    Text("\(group.files.count.formatted()) kopya · \(formattedBytes(group.byteCount)) / dosya")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(.secondary)
                        .textCase(nil)
                }
            }
        }
        .listStyle(.inset(alternatesRowBackgrounds: true))
        .contextMenu(forSelectionType: URL.self) { selection in
            if !selection.isEmpty {
                Button("Kaldırmak Üzere İşaretle", systemImage: "checkmark.circle") {
                    model.selection = selection
                    model.markSelection()
                }
                Button("İşareti Kaldır", systemImage: "circle") {
                    model.selection = selection
                    model.unmarkSelection()
                }
                if selection.count == 1, let url = selection.first {
                    Button("Finder’da Göster", systemImage: "arrow.up.forward.app") {
                        NSWorkspace.shared.activateFileViewerSelecting([url])
                    }
                }
            }
        } primaryAction: { selection in
            if selection.count == 1 { quickLookURL = selection.first }
        }
    }

    private func resultRow(_ file: PhotoFile) -> some View {
        let marked = model.review.marked.contains(file.id)
        return HStack(spacing: 10) {
            ThumbnailView(file: file, pixelSize: 40)
                .frame(width: 40, height: 34)
                .accessibilityHidden(true)

            VStack(alignment: .leading, spacing: 3) {
                Text(file.name)
                    .font(.body.weight(.medium))
                    .lineLimit(1)
                    .truncationMode(.middle)
                Text(file.url.deletingLastPathComponent().path(percentEncoded: false))
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
                    .truncationMode(.middle)
            }

            Spacer(minLength: 8)
            if marked {
                Image(systemName: "checkmark.circle.fill")
                    .foregroundStyle(.tint)
                    .help("Kaldırmak üzere işaretli")
                    .accessibilityLabel("Kaldırmak üzere işaretli")
            }
        }
        .padding(.vertical, 3)
    }

    private func summary(_ report: ScanReport) -> some View {
        VStack(alignment: .leading, spacing: 7) {
            if let status = model.status {
                Text(status)
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            HStack {
                Text("\(report.groups.count.formatted()) grup · \(model.review.marked.count.formatted()) işaretli")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .monospacedDigit()
                Spacer()
                if report.issueCount > 0 {
                    Button("\(report.issueCount.formatted()) okuma sorunu", systemImage: "exclamationmark.triangle") {
                        showsIssues = true
                    }
                    .foregroundStyle(.orange)
                    .buttonStyle(.borderless)
                }
            }
            if !report.groups.isEmpty {
                HStack {
                    Button("Seçileni İşaretle", systemImage: "checkmark.circle", action: model.markSelection)
                        .keyboardShortcut("m", modifiers: [.command, .shift])
                    Button("İşareti Kaldır", action: model.unmarkSelection)
                }
                .disabled(model.selection.isEmpty)
            }
        }
        .padding(12)
        .background(.bar)
    }

    private var inspector: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Önizleme")
                .font(.headline)
                .accessibilityAddTraits(.isHeader)
            if let file = model.focusedFile {
                ThumbnailView(file: file, pixelSize: 600, cornerRadius: 9, placeholderSize: 30)
                    .frame(minHeight: 110, idealHeight: 235, maxHeight: 315)
                    .help("Büyük önizleme için boşluk tuşuna bas")
                Text(file.name)
                    .font(.title3.weight(.semibold))
                    .lineLimit(2)
                    .textSelection(.enabled)
                LabeledContent("Boyut", value: formattedBytes(file.byteCount))
                LabeledContent("Değiştirilme", value: file.modificationDate.formatted(date: .abbreviated, time: .shortened))
                Text(file.url.deletingLastPathComponent().path(percentEncoded: false))
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .textSelection(.enabled)
                    .lineLimit(4)
                    .truncationMode(.middle)
                Button("Finder’da Göster", systemImage: "arrow.up.forward.app") {
                    NSWorkspace.shared.activateFileViewerSelecting([file.url])
                }
            } else {
                Text("Önizlemek için bir sonuç seç.")
                    .foregroundStyle(.secondary)
            }
            Spacer(minLength: 0)
        }
        .padding(16)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .background(.background)
    }

    private func issueSheet(_ report: ScanReport) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Okuma Sorunları")
                .font(.title2.weight(.semibold))
            if report.issues.count < report.issueCount {
                Text("İlk \(report.issues.count.formatted()) kayıt gösteriliyor.")
                    .foregroundStyle(.secondary)
            }
            List(report.issues) { issue in
                VStack(alignment: .leading, spacing: 4) {
                    Text(issue.url.path(percentEncoded: false))
                        .textSelection(.enabled)
                    Text(issue.message)
                        .foregroundStyle(.secondary)
                }
                .padding(.vertical, 4)
            }
            Button("Kapat") { showsIssues = false }
                .keyboardShortcut(.defaultAction)
                .frame(maxWidth: .infinity, alignment: .trailing)
        }
        .padding(20)
        .frame(minWidth: 500, idealWidth: 620, minHeight: 300, idealHeight: 400)
    }
}

private func formattedBytes(_ byteCount: Int64) -> String {
    byteCount.formatted(.byteCount(style: .file))
}
