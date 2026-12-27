import AppKit
import Observation
import VoidSweepCore

enum SimilarityPreset: Int, CaseIterable {
    case exact = 100
    case standard = 90
    case expanded = 88
    case broad = 86
}

@MainActor
@Observable
final class SweepModel {
    private(set) var sources: [URL] = []
    private(set) var report: ScanReport?
    private(set) var progress: ScanProgress?
    private(set) var isScanning = false
    private(set) var isCancelling = false
    private(set) var similarityThreshold = SimilarityPreset.standard.rawValue
    private var pendingThreshold: Int?
    private var failedTargets: Set<URL> = []
    private var reviewID = UUID()
    private(set) var completedBytes: Int64 = 0
    var displayedThreshold: Int { pendingThreshold ?? similarityThreshold }
    private(set) var isRefining = false
    private(set) var similarityProgress: PhotoSimilarityIndex.Progress?
    private(set) var status: String?
    private(set) var review = ReviewMarks(groups: [])
    private(set) var cleanupStatus: String?
    private(set) var cleanupIssues: [ScanIssue] = []
    private(set) var history: [CleanupBatch] = []
    private(set) var historyError: String?
    private(set) var cleanupActivity: CleanupActivity?
    private(set) var recycleFolder: URL?
    var selection: Set<URL> = []
    private(set) var previousSources: [URL]
    @ObservationIgnored private let cacheDirectory: URL?

    @ObservationIgnored private var worker: Task<ScanReport, Error>?
    @ObservationIgnored private var activeScan: UUID?
    @ObservationIgnored private var indexWorker: Task<PhotoSimilarityIndex, Error>?
    @ObservationIgnored private var indexRequest: UUID?
    @ObservationIgnored private var groupingWorker: Task<ScanReport, Error>?
    @ObservationIgnored private var groupingRequest: UUID?
    @ObservationIgnored private var similarityIndex: PhotoSimilarityIndex?
    @ObservationIgnored private let cleanup: CleanupService
    @ObservationIgnored private let defaults: UserDefaults
    @ObservationIgnored private var detailsCache: [DetailsCacheKey: MediaDetails] = [:]
    private var reviewBeforeAutomaticMarks: ReviewMarks?
    private var scanReport: ScanReport?
    private var removedFromScan: Set<URL> = []
    private var scanBatches: Set<UUID> = []
    private var filesByID: [URL: MediaFile] = [:]
    private var resultOrder: [URL: Int] = [:]

    init(cleanup: CleanupService = CleanupService(), defaults: UserDefaults = .standard,
         cacheDirectory: URL? = nil) {
        self.cacheDirectory = cacheDirectory
        previousSources = (defaults.stringArray(forKey: "lastScanRoots") ?? [])
            .filter { $0.hasPrefix("/") }
            .map { URL(filePath: $0, directoryHint: .isDirectory) }
        self.cleanup = cleanup
        self.defaults = defaults
        recycleFolder = defaults.string(forKey: "nasRecycleFolder")
            .map { URL(filePath: $0, directoryHint: .isDirectory) }
    }

    var focusedFile: MediaFile? {
        guard let id = selection.min(by: {
            resultOrder[$0, default: .max] < resultOrder[$1, default: .max]
        }) else { return nil }
        return filesByID[id]
    }

    var isBusy: Bool { pendingThreshold != nil || isScanning || isRefining || cleanupActivity != nil }
    var canAdjustSimilarity: Bool { !isScanning && cleanupActivity == nil }
    var canStart: Bool { !sources.isEmpty && !isBusy }
    var canMove: Bool { !review.marked.isEmpty && !isBusy }
    var canUndoAutomaticMarks: Bool { reviewBeforeAutomaticMarks != nil && !isBusy }

    func details(for file: MediaFile) async -> MediaDetails? {
        guard let key = detailsKey(for: file) else { return nil }
        if let cached = detailsCache[key] { return cached }
        guard let details = await MediaDetails.read(from: file),
              !Task.isCancelled, detailsKey(for: file) == key else { return nil }
        detailsCache[key] = details
        return details
    }

    private func detailsKey(for file: MediaFile) -> DetailsCacheKey? {
        guard let group = review.group(for: file.id) else { return nil }
        let id = group.match == .exact ? group.id : file.id.absoluteString
        return DetailsCacheKey(id: id, kind: file.kind)
    }

    func chooseFolders() {
        guard !isBusy else { return }
        let panel = NSOpenPanel()
        panel.title = "Tarama klasörlerini seç"
        panel.prompt = "Klasör Ekle"
        panel.canChooseDirectories = true
        panel.canChooseFiles = false
        panel.allowsMultipleSelection = true
        panel.canCreateDirectories = false

        let completion: (NSApplication.ModalResponse) -> Void = { [weak self] response in
            guard response == .OK else { return }
            self?.addSources(panel.urls)
        }
        if let window = NSApp.keyWindow {
            panel.beginSheetModal(for: window, completionHandler: completion)
        } else {
            panel.begin(completionHandler: completion)
        }
    }

    func removeSource(_ source: URL) {
        guard !isBusy else { return }
        sources.removeAll { $0 == source }
        clearResults()
    }

    func restoreSources() {
        guard !isBusy, sources.isEmpty, !previousSources.isEmpty else { return }
        addSources(previousSources)
        let saved = defaults.integer(forKey: "lastScanThreshold")
        setSimilarityThreshold((10...100).contains(saved) ? saved : SimilarityPreset.standard.rawValue)
        status = "Klasörleri kontrol edip Tara’ya basın. Değişmeyen dosyaların kayıtlı analizleri kullanılacak."
    }

    func forgetSources() {
        previousSources = []
        defaults.removeObject(forKey: "lastScanRoots")
        defaults.removeObject(forKey: "lastScanThreshold")
    }

    func startScan() {
        guard canStart else { return }
        clearResults()
        isScanning = true
        let scanID = UUID()
        activeScan = scanID
        let roots = sources
        let cacheDirectory = cacheDirectory
        if cacheDirectory != nil {
            previousSources = sources
            defaults.set(sources.map { $0.path(percentEncoded: false) }, forKey: "lastScanRoots")
            defaults.set(similarityThreshold, forKey: "lastScanThreshold")
        }
        let recycleFolder = recycleFolder
        let publish: @Sendable (ScanProgress) -> Void = { [weak self] update in
            Task { @MainActor in
                guard let self, self.activeScan == scanID else { return }
                self.progress = update
            }
        }
        let task = Task.detached(priority: .userInitiated) {
            try await ExactDuplicateScanner(cacheDirectory: cacheDirectory).scan(
                roots: roots, excludingRecycleFolder: recycleFolder, onProgress: publish
            )
        }
        worker = task
        Task { @MainActor in
            let outcome = await task.result
            guard self.activeScan == scanID else { return }
            let wasCancelled = self.isCancelling
            self.activeScan = nil
            self.worker = nil
            self.progress = nil
            self.isScanning = false
            self.isCancelling = false

            if wasCancelled {
                self.status = "Tarama iptal edildi."
                return
            }

            switch outcome {
            case .success(let report):
                self.scanReport = report
                self.updateGroups()
            case .failure(let error):
                self.status = error.localizedDescription
            }
        }
    }

    func cancelScan() {
        guard let worker, !isCancelling else { return }
        isCancelling = true
        worker.cancel()
    }

    func previewThreshold(_ value: Int) {
        guard canAdjustSimilarity else { return }
        pendingThreshold = value
    }

    func finishThresholdEdit() {
        guard let pendingThreshold else { return }
        setSimilarityThreshold(pendingThreshold)
    }

    func setSimilarityThreshold(_ value: Int) {
        pendingThreshold = nil
        guard canAdjustSimilarity else { return }
        let threshold = min(100, max(10, value))
        guard threshold != similarityThreshold else { return }
        resetCleanupFeedback()
        similarityThreshold = threshold
        if scanReport != nil && !previousSources.isEmpty {
            defaults.set(threshold, forKey: "lastScanThreshold")
        }
        status = review.marked.isEmpty ? nil : "Eşik değişti ve işaretler temizlendi."
        review.clearMarks()
        reviewBeforeAutomaticMarks = nil
        updateGroups()
    }

    private func updateGroups() {
        groupingWorker?.cancel()
        groupingWorker = nil
        groupingRequest = nil
        guard let scanReport else { return }
        let removed = removedFromScan
        let threshold = similarityThreshold

        if threshold == 100 {
            stopRefinement()
            show(scanReport.excluding(removed))
        } else if let similarityIndex {
            isRefining = true
            let request = UUID()
            groupingRequest = request
            let task = Task.detached(priority: .userInitiated) {
                try await Task.sleep(for: .milliseconds(100))
                return try similarityIndex.results(from: scanReport, threshold: threshold, excluding: removed)
            }
            groupingWorker = task
            Task { @MainActor in
                let outcome = await task.result
                guard self.groupingRequest == request else { return }
                self.stopRefinement()
                switch outcome {
                case .success(let report): self.show(report)
                case .failure(let error): self.showExactAfterSimilarityError(error)
                }
            }
        } else if indexWorker == nil {
            buildSimilarityIndex(for: scanReport, excluding: removed)
        }
    }

    private func buildSimilarityIndex(for report: ScanReport, excluding removed: Set<URL>) {
        isRefining = true
        let request = UUID()
        indexRequest = request
        let publish: @Sendable (PhotoSimilarityIndex.Progress) -> Void = { [weak self] update in
            Task { @MainActor in
                guard let self, self.indexRequest == request else { return }
                self.similarityProgress = update
            }
        }
        let task = Task.detached(priority: .userInitiated) {
            try await PhotoSimilarityIndex(report: report, excluding: removed, onProgress: publish)
        }
        indexWorker = task
        Task { @MainActor in
            let outcome = await task.result
            guard self.indexRequest == request else { return }
            self.indexWorker = nil
            self.indexRequest = nil
            self.similarityProgress = nil
            switch outcome {
            case .success(let index):
                self.similarityIndex = index
                self.updateGroups()
            case .failure(let error):
                self.showExactAfterSimilarityError(error)
            }
        }
    }

    private func stopRefinement() {
        indexRequest = nil
        indexWorker?.cancel()
        indexWorker = nil
        groupingRequest = nil
        groupingWorker?.cancel()
        groupingWorker = nil
        similarityProgress = nil
        isRefining = false
    }

    private func showExactAfterSimilarityError(_ error: Error) {
        stopRefinement()
        similarityThreshold = 100
        status = error.localizedDescription
        if let scanReport { show(scanReport.excluding(removedFromScan)) }
    }

    private func resetCleanupFeedback() {
        cleanupStatus = nil
        cleanupIssues = []
        completedBytes = 0
        reviewID = UUID()
    }

    func clearMarks() {
        guard !isBusy else { return }
        resetCleanupFeedback()
        review.clearMarks()
        reviewBeforeAutomaticMarks = nil
        status = "Kaldırma işaretleri temizlendi."
    }

    func unlock(_ id: URL) {
        guard !isBusy else { return }
        resetCleanupFeedback()
        reviewBeforeAutomaticMarks = nil
        review.unlock(id)
        status = "Kilit kaldırıldı. Dosya işaretlenmedi."
    }

    func markSelection() {
        guard !isBusy else { return }
        resetCleanupFeedback()
        reviewBeforeAutomaticMarks = nil
        let keptCount = review.mark(selection)
        if !selection.isDisjoint(with: review.locked) {
            status = "Kilitli dosyalar işaretlenmedi."
        } else {
            status = keptCount > 0 ? "Her grupta en az bir dosya işaretsiz bırakıldı." : nil
        }
    }

    func unmarkSelection() {
        guard !isBusy else { return }
        resetCleanupFeedback()
        reviewBeforeAutomaticMarks = nil
        review.unmark(selection)
        status = nil
    }

    func markAutomatically() {
        guard !isBusy, let report, !report.groups.isEmpty else { return }
        resetCleanupFeedback()
        let previous = review
        review.markAutomatically()
        review.unmark(failedTargets)
        if previous.marked != review.marked {
            reviewBeforeAutomaticMarks = previous
        }
        let hasMotion = report.groups.contains { group in
            if case .motion = group.match { return true }
            return false
        }
        var message = "Her grupta en az bir kopya korundu."
        if !failedTargets.isEmpty { message += " Önceki işlemde hata veren dosyalar atlandı." }
        if hasMotion { message += " Sesi ve ara sahneleri kontrol edin." }
        status = message
    }

    func undoAutomaticMarks() {
        guard !isBusy, let previous = reviewBeforeAutomaticMarks else { return }
        resetCleanupFeedback()
        review = previous
        reviewBeforeAutomaticMarks = nil
        status = "Otomatik işaretleme geri alındı."
    }

    func preserve(_ id: URL) {
        guard !isBusy, let group = review.group(for: id) else { return }
        resetCleanupFeedback()
        reviewBeforeAutomaticMarks = nil
        review.preserve(id)
        review.unmark(failedTargets.intersection(group.files.map(\.id)))
        status = "Kopya kilitlendi. Otomatik işaretleme bu dosyayı atlayacak."
    }

    func moveMarked(to destination: NASCleanupDestination) {
        guard canMove, let report else { return }
        let marked = review.marked
        let recycleFolder = recycleFolder
        runCleanup(.moving) { cleanup in
            try await cleanup.moveMarked(
                marked, in: report.groups, nasDestination: destination, recycleFolder: recycleFolder
            )
        }
    }

    func deletionPlan() -> DeletionPlan? {
        guard canMove, let report else { return nil }
        return DeletionPlan(id: reviewID, threshold: similarityThreshold, groups: report.groups, marked: review.marked)
    }

    func deleteMarkedPermanently(_ plan: DeletionPlan, confirmation: String) {
        guard canMove, let report, plan.id == reviewID, plan.accepts(confirmation),
              plan.threshold == similarityThreshold, plan.marked == review.marked else { return }
        let marked = review.marked
        let recycleFolder = recycleFolder
        runCleanup(.deleting) { cleanup in
            try await cleanup.deleteMarkedPermanently(marked, in: report.groups, recycleFolder: recycleFolder)
        }
    }

    func setRecycleFolder(_ url: URL?) {
        recycleFolder = url?.standardizedFileURL
        defaults.set(recycleFolder?.path, forKey: "nasRecycleFolder")
    }

    func undo(_ batch: CleanupBatch) {
        guard !isBusy else { return }
        runCleanup(.undoing) { cleanup in
            try await cleanup.undo(batchID: batch.id)
        }
    }

    func loadHistory() async {
        do {
            let report = try await cleanup.historyReport()
            history = report.batches
            historyError = report.unreadable == 0 ? nil
                : "\(report.unreadable.formatted()) geri alma kaydı okunamadı. Kayıtlar diskte korundu."
        } catch {
            history = []
            historyError = error.localizedDescription
        }
    }

    private func runCleanup(
        _ activity: CleanupActivity,
        operation: @escaping (CleanupService) async throws -> CleanupResult
    ) {
        let attempted: Set<URL> = activity == .undoing ? [] : review.marked
        cleanupActivity = activity
        resetCleanupFeedback()
        status = nil
        review.clearMarks()
        reviewBeforeAutomaticMarks = nil
        Task { @MainActor in
            defer { cleanupActivity = nil }
            do {
                let result = try await operation(cleanup)
                failedTargets.formUnion(attempted.subtracting(result.completed))
                if activity != .undoing { failedTargets.subtract(result.completed) }
                applyCleanup(result, activity: activity)
            } catch {
                failedTargets.formUnion(attempted)
                cleanupStatus = error.localizedDescription
            }
            await loadHistory()
        }
    }

    private func applyCleanup(_ result: CleanupResult, activity: CleanupActivity) {
        if activity != .undoing {
            completedBytes = result.completed.reduce(Int64(0)) { $0 + (filesByID[$1]?.byteCount ?? 0) }
        }
        let previousScan = activity == .undoing && !scanBatches.contains(result.batchID)
        let needsRescan = previousScan && scanReport != nil && !result.completed.isEmpty
        if !previousScan && !result.completed.isEmpty {
            switch activity {
            case .moving, .deleting:
                if activity == .moving { scanBatches.insert(result.batchID) }
                removedFromScan.formUnion(result.completed)
            case .undoing:
                removedFromScan.subtract(result.completed)
                scanReport = scanReport?.refreshingFiles(from: result)
                similarityIndex?.refreshRestoredFiles(from: result)
            }
            updateGroups()
        }
        cleanupIssues = result.issues
        let count = result.completed.count.formatted()
        let action = switch activity {
        case .moving: "taşındı"
        case .deleting: "kalıcı olarak silindi"
        case .undoing: "geri alındı"
        }
        let failure = cleanupIssues.isEmpty ? "" : " · \(cleanupIssues.count.formatted()) sorun"
        let rescan = needsRescan ? " · Sonuçları güncellemek için yeniden tara" : ""
        let size = completedBytes.formatted(.byteCount(style: .file))
        let amount = switch activity {
        case .deleting where !result.completed.isEmpty: " · Tahmini kazanım \(size)"
        case .moving where !result.completed.isEmpty: " · \(size) hâlâ diskte"
        default: ""
        }
        cleanupStatus = "\(count) dosya \(action)\(amount)\(failure)\(rescan)"
    }

    func addSources(_ urls: [URL]) {
        guard !isBusy else { return }
        var existing = Set(sources)
        let additions = urls.map(\.standardizedFileURL).filter { existing.insert($0).inserted }
        guard !additions.isEmpty else { return }
        sources.append(contentsOf: additions)
        clearResults()
    }

    private func show(_ report: ScanReport) {
        reviewID = UUID()
        self.report = report
        reviewBeforeAutomaticMarks = nil
        review = ReviewMarks(groups: report.groups, locked: review.locked)
        let files = report.groups.flatMap(\.files)
        filesByID = Dictionary(uniqueKeysWithValues: files.map { ($0.id, $0) })
        resultOrder = Dictionary(uniqueKeysWithValues: files.enumerated().map { ($0.element.id, $0.offset) })
        selection.formIntersection(filesByID.keys)
        if selection.isEmpty, let firstResult = files.first { selection = [firstResult.id] }
    }

    private func clearResults() {
        resetCleanupFeedback()
        failedTargets = []
        pendingThreshold = nil
        stopRefinement()
        similarityIndex = nil
        report = nil
        scanReport = nil
        removedFromScan = []
        scanBatches = []
        status = nil
        detailsCache = [:]
        reviewBeforeAutomaticMarks = nil
        let remainingLocks = review.locked.filter { file in
            sources.contains { root in file.path.hasPrefix(root.path == "/" ? "/" : root.path + "/") }
        }
        review = ReviewMarks(groups: [], locked: remainingLocks)
        selection = []
        filesByID = [:]
        resultOrder = [:]
    }
}

private struct DetailsCacheKey: Hashable {
    let id: String
    let kind: MediaKind
}

enum CleanupActivity {
    case moving
    case deleting
    case undoing

    var title: String {
        switch self {
        case .moving: "Dosyalar taşınıyor…"
        case .deleting: "Dosyalar kalıcı olarak siliniyor…"
        case .undoing: "Dosyalar geri alınıyor…"
        }
    }
}

/// Snapshot of the reviewed selection. A new round invalidates any open confirmation.
struct DeletionPlan: Identifiable {
    let id: UUID
    let threshold: Int
    let marked: Set<URL>
    let files: [MediaFile]
    let similar: Set<URL>
    var similarCount: Int { similar.count }
    let motionCount: Int
    let bytes: Int64
    var exactCount: Int { files.count - similarCount }

    fileprivate init(id: UUID, threshold: Int, groups: [DuplicateGroup], marked: Set<URL>) {
        self.id = id
        self.threshold = threshold
        self.marked = marked
        var files: [MediaFile] = []
        var similar: Set<URL> = []
        var motion = 0
        for group in groups {
            for file in group.files where marked.contains(file.id) {
                files.append(file)
                if group.match != .exact { similar.insert(file.id) }
                if case .motion = group.match { motion += 1 }
            }
        }
        self.files = files
        self.similar = similar
        motionCount = motion
        bytes = files.reduce(0) { $0 + $1.byteCount }
    }

    func accepts(_ input: String) -> Bool {
        guard !files.isEmpty, files.count == marked.count else { return false }
        return similarCount == 0 || ["SİL", "SIL"].contains(
            input.trimmingCharacters(in: .whitespacesAndNewlines).uppercased()
        )
    }
}
