import AppKit
import QuickLook
import SwiftUI
import VoidSweepCore

struct SweepWindow: View {
    @ViewState private var model = SweepModel(
        cacheDirectory: URL.applicationSupportDirectory.appending(path: "VoidSweep/Index", directoryHint: .isDirectory)
    )
    @ViewState private var quickLookURL: URL?
    @ViewState private var showsIssues = false
    @ViewState private var showsCleanup = false
    @ViewState private var showsPermanentDelete = false
    @ViewState private var showsHistory = false
    @ViewState private var showsCleanupIssues = false
    @AppStorage("nasCleanupDestination") private var nasDestination = NASCleanupDestination.shareRecycle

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
                    .disabled(model.isBusy)
            }
            ToolbarItemGroup {
                Button("Quick Look", systemImage: "eye") {
                    quickLookURL = model.focusedFile?.url
                }
                .keyboardShortcut(.space, modifiers: [])
                .disabled(model.focusedFile == nil || model.cleanupActivity != nil)

                Button("Taşıma Geçmişi", systemImage: "clock.arrow.circlepath") {
                    showsHistory = true
                }
                .disabled(model.isScanning)

                if model.isScanning {
                    Button("İptal Et", role: .cancel, action: model.cancelScan)
                        .disabled(model.isCancelling)
                } else if model.isRefining {
                    Button("Birebir Sonuçlara Dön", systemImage: "xmark.circle") {
                        model.setSimilarityThreshold(100)
                    }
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
                issueSheet(
                    title: "Okuma Sorunları",
                    issues: report.issues,
                    total: report.issueCount,
                    dismiss: { showsIssues = false }
                )
            }
        }
        .sheet(isPresented: $showsCleanup) {
            cleanupConfirmation
        }
        .alert("İşaretli \(model.review.marked.count.formatted()) dosya kalıcı olarak silinsin mi?",
               isPresented: $showsPermanentDelete) {
            Button("Vazgeç", role: .cancel) {}
            Button("Kalıcı Olarak Sil", role: .destructive) {
                model.deleteMarkedPermanently()
            }
        } message: {
            Text("Dosyalar Mac veya NAS çöp kutusuna taşınmadan silinecek. Bu işlem geri alınamaz. Benzer dosyalar farklı görüntüler veya sesler içerebilir.")
        }
        .sheet(isPresented: $showsHistory) {
            cleanupHistory
                .task { await model.loadHistory() }
        }
        .sheet(isPresented: $showsCleanupIssues) {
            issueSheet(
                title: "Dosya İşlemi Sorunları", issues: model.cleanupIssues,
                total: model.cleanupIssues.count, dismiss: { showsCleanupIssues = false }
            )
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
                        .disabled(model.isBusy)
                        .help("Klasörü listeden çıkar")
                        .accessibilityLabel("Klasörü listeden çıkar")
                    }
                    .padding(.vertical, 4)
                    .help(source.path(percentEncoded: false))
                }

                Button("Klasör Ekle", systemImage: "plus", action: model.chooseFolders)
                    .buttonStyle(.borderless)
                    .disabled(model.isBusy)
                    .padding(.vertical, 4)
            }
            if !model.previousSources.isEmpty {
                Section("Son tarama") {
                    if model.sources.isEmpty {
                        Button("Klasörleri Geri Getir", systemImage: "arrow.clockwise", action: model.restoreSources)
                            .help(model.previousSources.map { $0.path(percentEncoded: false) }.joined(separator: "\n"))
                    }
                    Button("Klasörleri Unut", action: model.forgetSources)
                        .help("Son klasör listesini ve eşiği unutur. Yerel analiz indeksi korunur.")
                }
                .disabled(model.isBusy)
                .buttonStyle(.borderless)
            }
        }
        .listStyle(.sidebar)
    }

    private var results: some View {
        VStack(spacing: 0) {
            similarityControls
            Divider()
            resultContent
        }
    }

    private var similarityControls: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack {
                Text("Medya Benzerliği")
                    .font(.subheadline.weight(.semibold))
                Spacer()
                Menu("Hazır eşikler") {
                    ForEach(SimilarityPreset.allCases, id: \.self) { preset in
                        Button("\(preset.title) · \(percentage(preset.rawValue))") {
                            model.setSimilarityThreshold(preset.rawValue)
                        }
                    }
                }
                .menuStyle(.borderlessButton)
                .fixedSize()
                .disabled(!model.canAdjustSimilarity)
                .help("Seçilen eşik tüm medya türlerine uygulanır. Eşik değişince işaretler temizlenir.")
                Text(percentage(model.displayedThreshold))
                    .font(.subheadline.monospacedDigit())
            }
            HStack(spacing: 8) {
                Text(percentage(10))
                Slider(value: Binding(
                    get: { Double(model.displayedThreshold) },
                    set: { value in
                        model.previewThreshold(Int(value.rounded()))
                        if NSApp.currentEvent?.type == .keyDown { model.finishThresholdEdit() }
                    }
                ), in: 10...100, step: 1, onEditingChanged: { editing in
                    if !editing { model.finishThresholdEdit() }
                })
                .labelsHidden()
                .accessibilityLabel("Medya Benzerliği")
                .accessibilityValue(percentage(model.displayedThreshold))
                .accessibilityAdjustableAction { direction in
                    switch direction {
                    case .increment: model.setSimilarityThreshold(model.displayedThreshold + 1)
                    case .decrement: model.setSimilarityThreshold(model.displayedThreshold - 1)
                    @unknown default: break
                    }
                }
                .disabled(!model.canAdjustSimilarity)
                Text(percentage(100))
            }
            .font(.caption.monospacedDigit())
            Text(model.displayedThreshold == 100
                 ? "Yalnızca birebir eşleşmeler"
                 : "Fotoğraflar, hareketli GIF ve WebP dosyaları ile videolar görsel olarak karşılaştırılır.")
                .font(.caption)
                .foregroundStyle(.secondary)
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 10)
        .background(.bar)
    }

    @ViewBuilder
    private var resultContent: some View {
        if model.isScanning {
            scanningView
        } else if model.isRefining {
            VStack(alignment: .leading, spacing: 10) {
                if let progress = model.similarityProgress, progress.total > 0 {
                    ProgressView(value: Double(progress.completed), total: Double(progress.total)) {
                        Text("Görsel izler hazırlanıyor")
                    } currentValueLabel: {
                        Text("\(progress.completed.formatted()) / \(progress.total.formatted())")
                    }
                } else {
                    ProgressView("Benzerlik grupları hazırlanıyor")
                }
            }
            .frame(maxWidth: 300)
            .padding(28)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        } else if let report = model.report {
            VStack(spacing: 0) {
                if report.groups.isEmpty {
                    ContentUnavailableView(
                        report.issueCount == 0 ? "Bu eşikte eşleşme bulunamadı" : "Okunabilen dosyalarda eşleşme bulunamadı",
                        systemImage: "checkmark.circle",
                        description: Text("\(report.mediaCount.formatted()) fotoğraf ve video dosyası tarandı.")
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
                    model.sources.isEmpty ? "Bir medya klasörü ekle" : "Klasörler taramaya hazır",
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
            .safeAreaInset(edge: .bottom, spacing: 0) {
                cleanupFeedback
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
                    Text("Fotoğraf ve videolar aranıyor")
                }
                Text("\((model.progress?.mediaCount ?? 0).formatted()) medya dosyası bulundu")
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
                    Text(groupTitle(group))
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
                    Button("Bu Kopyayı Koru", systemImage: "checkmark.shield") {
                        model.preserve(url)
                    }
                    Button("Finder’da Göster", systemImage: "arrow.up.forward.app") {
                        NSWorkspace.shared.activateFileViewerSelecting([url])
                    }
                }
            }
        } primaryAction: { selection in
            if selection.count == 1 { quickLookURL = selection.first }
        }
    }

    private func groupTitle(_ group: DuplicateGroup) -> String {
        let count = group.files.count.formatted()
        switch group.match {
        case .exact: return "Birebir · \(count) dosya · \(formattedBytes(group.byteCount)) / dosya"
        case .motion(let score): return "Benzer hareketli medya · \(count) dosya · En az \(percentage(score))"
        case .similar(let score): return "Benzer fotoğraflar · \(count) dosya · Referansa en az \(percentage(score))"
        }
    }

    private func resultRow(_ file: MediaFile) -> some View {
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
            let date = file.modificationDate.formatted(date: .abbreviated, time: .shortened)
            Text(date)
                .font(.caption2)
                .foregroundStyle(.secondary)
                .lineLimit(1)
                .help("Değiştirilme: \(date)")
                .accessibilityLabel("Değiştirilme \(date)")
            if marked {
                Image(systemName: "checkmark.circle.fill")
                    .foregroundStyle(.tint)
                    .help("Kaldırmak üzere işaretli")
                    .accessibilityLabel("Kaldırmak üzere işaretli")
            } else if model.review.isKeeper(file.id) {
                Image(systemName: "checkmark.shield.fill")
                    .foregroundStyle(.green)
                    .help("Korunacak kopya")
                    .accessibilityLabel("Korunacak kopya")
            }
        }
        .padding(.vertical, 3)
    }

    private func summary(_ report: ScanReport) -> some View {
        VStack(alignment: .leading, spacing: 7) {
            cleanupFeedback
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
            if report.cacheUnavailable {
                Text("Yerel indeks kullanılamıyor. Tarama kayıtlı analizler olmadan sürdürüldü.")
                    .font(.caption).foregroundStyle(.orange)
            } else if report.reusedDigests + report.reusedVisuals > 0 {
                Text("İndeksten alınan \(report.reusedDigests.formatted()) dosya özeti ve \(report.reusedVisuals.formatted()) görsel iz")
                    .font(.caption).foregroundStyle(.secondary)
            }
            if !report.groups.isEmpty {
                HStack(spacing: 10) {
                    Button("Otomatik İşaretle", systemImage: "wand.and.stars", action: model.markAutomatically)
                        .help("Benzer gruplarda çözünürlüğü, birebir kopyalarda tarihi önceliklendirir. Her grupta bir kopyayı koruyup diğerlerini işaretler.")
                        .disabled(model.isBusy)
                    if model.canUndoAutomaticMarks {
                        Button("İşaretlemeyi Geri Al", action: model.undoAutomaticMarks)
                            .buttonStyle(.borderless)
                    }
                }
                HStack {
                    Group {
                        Button("Seçileni İşaretle", systemImage: "checkmark.circle", action: model.markSelection)
                            .keyboardShortcut("m", modifiers: [.command, .shift])
                        Button("İşareti Kaldır", action: model.unmarkSelection)
                    }
                    .disabled(model.selection.isEmpty || model.isBusy)
                }
                HStack {
                    Button("Kalıcı Olarak Sil…", role: .destructive) {
                        quickLookURL = nil
                        showsPermanentDelete = true
                    }
                    .disabled(!model.canMove)
                    Spacer(minLength: 4)
                    Button("İşaretlileri Taşı", systemImage: "trash") {
                        quickLookURL = nil
                        showsCleanup = true
                    }
                    .buttonStyle(.borderedProminent)
                    .disabled(!model.canMove)
                }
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
                MediaInspector(file: file, model: model)
                    .id(file.id)
            } else {
                Text("Önizlemek için bir sonuç seç.")
                    .foregroundStyle(.secondary)
                Spacer(minLength: 0)
            }
        }
        .padding(16)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .background(.background)
    }

    @ViewBuilder
    private var cleanupFeedback: some View {
        if let activity = model.cleanupActivity {
            ProgressView(activity.title)
                .controlSize(.small)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.vertical, 6)
        } else if let status = model.cleanupStatus {
            HStack {
                Text(status)
                    .foregroundStyle(.secondary)
                Spacer()
                if !model.cleanupIssues.isEmpty {
                    Button("Ayrıntılar", systemImage: "exclamationmark.triangle") {
                        showsCleanupIssues = true
                    }
                    .buttonStyle(.borderless)
                }
            }
            .font(.caption)
            .padding(.vertical, 6)
        }
    }

    private var cleanupConfirmation: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text("\(model.review.marked.count.formatted()) işaretli dosya taşınsın mı?")
                .font(.title2.weight(.semibold))
            Text("Yerel dosyalar Mac’in Çöp Sepeti’ne gider. Her iki konum için Taşıma Geçmişi’nden geri alabilirsin.")
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
            let similarCount = model.report?.groups.reduce(0) { count, group in
                guard group.match != .exact else { return count }
                return count + group.files.filter { model.review.marked.contains($0.id) }.count
            } ?? 0
            if similarCount > 0 {
                Text("\(similarCount.formatted()) dosya benzer gruplardan işaretlendi. Hareketli GIF, WebP ve videolarda yalnızca beş kare karşılaştırılır. Ses ve diğer sahneler farklı olabilir. Korunacak dosyaları kontrol edin.")
                    .font(.callout)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Picker("NAS hedefi", selection: $nasDestination) {
                ForEach(NASCleanupDestination.allCases) { destination in
                    Text(destination.title).tag(destination)
                }
            }
            if nasDestination == .shareRecycle {
                HStack {
                    Text(model.recycleFolder?.path ?? "Paylaşım kökündeki #recycle")
                        .lineLimit(1)
                        .truncationMode(.middle)
                        .help(model.recycleFolder?.path ?? "Varsayılan ağ çöp klasörü")
                    Spacer()
                    Button("Klasör Seç…", action: chooseRecycleFolder)
                    if model.recycleFolder != nil {
                        Button("Varsayılanı Kullan") { model.setRecycleFolder(nil) }
                    }
                }
                Text("Seçilen çöp klasörü mevcut, yazılabilir ve dosyalarla aynı ağ paylaşımında olmalı.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            } else {
                Text("Dosyalar seçili NAS klasöründeki .VoidSweep-Quarantine klasörüne taşınır.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            HStack {
                Spacer()
                Button("Vazgeç") { showsCleanup = false }
                    .keyboardShortcut(.cancelAction)
                Button("Taşı") {
                    showsCleanup = false
                    model.moveMarked(to: nasDestination)
                }
                .buttonStyle(.borderedProminent)
                .disabled(!model.canMove)
            }
        }
        .padding(22)
        .frame(width: 450)
    }

    private func chooseRecycleFolder() {
        let panel = NSOpenPanel()
        panel.title = "Paylaşımın mevcut çöp klasörünü seç"
        panel.prompt = "Klasörü Kullan"
        panel.canChooseDirectories = true
        panel.canChooseFiles = false
        panel.canCreateDirectories = false
        panel.directoryURL = model.recycleFolder ?? model.sources.first
        if panel.runModal() == .OK, let url = panel.url {
            model.setRecycleFolder(url)
        }
    }

    private var cleanupHistory: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Taşıma Geçmişi")
                .font(.title2.weight(.semibold))

            if let error = model.historyError {
                Text(error)
                    .foregroundStyle(.secondary)
            }
            if model.history.isEmpty && model.historyError == nil {
                ContentUnavailableView("Geri alınacak taşıma yok", systemImage: "clock.arrow.circlepath")
            } else {
                List(model.history) { batch in
                    HStack {
                        VStack(alignment: .leading, spacing: 3) {
                            Text(batch.date.formatted(date: .abbreviated, time: .standard))
                            Text("\(batch.remainingCount.formatted()) dosya")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                        Spacer()
                        Button("Geri Al", systemImage: "arrow.uturn.backward") {
                            quickLookURL = nil
                            showsHistory = false
                            model.undo(batch)
                        }
                        .buttonStyle(.bordered)
                        .disabled(model.isBusy)
                    }
                    .padding(.vertical, 4)
                }
                .listStyle(.inset)
            }

            Button("Kapat") { showsHistory = false }
                .keyboardShortcut(.cancelAction)
                .frame(maxWidth: .infinity, alignment: .trailing)
        }
        .padding(18)
        .frame(width: 475, height: 330)
    }

    private func issueSheet(
        title: String, issues: [ScanIssue], total: Int, dismiss: @escaping () -> Void
    ) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(title)
                .font(.title2.weight(.semibold))
            if issues.count < total {
                Text("İlk \(issues.count.formatted()) kayıt gösteriliyor.")
                    .foregroundStyle(.secondary)
            }
            List(issues) { issue in
                VStack(alignment: .leading, spacing: 4) {
                    Text(issue.url.path(percentEncoded: false))
                        .textSelection(.enabled)
                    Text(issue.message)
                        .foregroundStyle(.secondary)
                }
                .padding(.vertical, 4)
            }
            Button("Kapat", action: dismiss)
                .keyboardShortcut(.defaultAction)
                .frame(maxWidth: .infinity, alignment: .trailing)
        }
        .padding(20)
        .frame(minWidth: 500, idealWidth: 620, minHeight: 300, idealHeight: 400)
    }
}

private extension SimilarityPreset {
    var title: String {
        switch self {
        case .exact: "Yalnızca birebir"
        case .standard: "Varsayılan"
        case .expanded: "Daha fazla eşleşme"
        case .broad: "Geniş inceleme"
        }
    }
}

private func percentage(_ value: Int) -> String {
    (Double(value) / 100).formatted(.percent)
}

private func formattedBytes(_ byteCount: Int64) -> String {
    byteCount.formatted(.byteCount(style: .file))
}
