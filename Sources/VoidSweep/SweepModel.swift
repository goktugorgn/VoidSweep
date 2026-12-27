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

    var isBusy: Bool { isScanning || isRefining || cleanupActivity != nil }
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
        similarityThreshold = threshold
        if scanReport != nil && !previousSources.isEmpty {
            defaults.set(threshold, forKey: "lastScanThreshold")
        }
        status = review.marked.isEmpty ? nil : "Eşik değişti ve işaretler temizlendi."
        review = ReviewMarks(groups: [])
        reviewBeforeAutomaticMarks = nil
        updateGroups()
    }

    private func updateGroups(keepingReview: Bool = false) {
        groupingWorker?.cancel()
        groupingWorker = nil
        groupingRequest = nil
        guard let scanReport else { return }
        let removed = removedFromScan
        let threshold = similarityThreshold

        if threshold == 100 {
            stopRefinement()
            show(scanReport.excluding(removed), keepingReview: keepingReview)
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
                case .success(let report): self.show(report, keepingReview: keepingReview)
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

    func markSelection() {
        guard !isBusy else { return }
        reviewBeforeAutomaticMarks = nil
        let keptCount = review.mark(selection)
        status = keptCount > 0
            ? "Her grupta en az bir dosya işaretsiz bırakıldı."
            : nil
    }

    func unmarkSelection() {
        guard !isBusy else { return }
        reviewBeforeAutomaticMarks = nil
        review.unmark(selection)
        status = nil
    }

    func markAutomatically() {
        guard !isBusy, let report, !report.groups.isEmpty else { return }
        let previous = review
        review.markAutomatically()
        if previous.marked != review.marked {
            reviewBeforeAutomaticMarks = previous
        }
        let hasMotion = report.groups.contains { group in
            if case .motion = group.match { return true }
            return false
        }
        status = hasMotion
            ? "Her grupta bir kopya korundu. Taşımadan önce sesi ve diğer sahneleri kontrol edin."
            : "Her grupta öncelikli kopya korundu."
    }

    func undoAutomaticMarks() {
        guard !isBusy, let previous = reviewBeforeAutomaticMarks else { return }
        review = previous
        reviewBeforeAutomaticMarks = nil
        status = "Otomatik işaretleme geri alındı."
    }

    func preserve(_ id: URL) {
        guard !isBusy else { return }
        reviewBeforeAutomaticMarks = nil
        review.preserve(id)
        status = nil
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

    func deleteMarkedPermanently() {
        guard canMove, let report else { return }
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
        cleanupActivity = activity
        cleanupStatus = nil
        cleanupIssues = []
        Task { @MainActor in
            defer { cleanupActivity = nil }
            do {
                let result = try await operation(cleanup)
                applyCleanup(result, activity: activity)
            } catch {
                cleanupStatus = error.localizedDescription
            }
            await loadHistory()
        }
    }

    private func applyCleanup(_ result: CleanupResult, activity: CleanupActivity) {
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
            updateGroups(keepingReview: true)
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
        cleanupStatus = "\(count) dosya \(action)\(failure)\(rescan)"
    }

    func addSources(_ urls: [URL]) {
        guard !isBusy else { return }
        var existing = Set(sources)
        let additions = urls.map(\.standardizedFileURL).filter { existing.insert($0).inserted }
        guard !additions.isEmpty else { return }
        sources.append(contentsOf: additions)
        clearResults()
    }

    private func show(_ report: ScanReport, keepingReview: Bool = false) {
        let previousMarks = keepingReview ? review.marked : []
        self.report = report
        reviewBeforeAutomaticMarks = nil
        review = ReviewMarks(groups: report.groups)
        review.mark(previousMarks)
        let files = report.groups.flatMap(\.files)
        filesByID = Dictionary(uniqueKeysWithValues: files.map { ($0.id, $0) })
        resultOrder = Dictionary(uniqueKeysWithValues: files.enumerated().map { ($0.element.id, $0.offset) })
        selection.formIntersection(filesByID.keys)
        if selection.isEmpty, let firstResult = files.first { selection = [firstResult.id] }
    }

    private func clearResults() {
        stopRefinement()
        similarityIndex = nil
        report = nil
        scanReport = nil
        removedFromScan = []
        scanBatches = []
        status = nil
        cleanupStatus = nil
        cleanupIssues = []
        detailsCache = [:]
        reviewBeforeAutomaticMarks = nil
        review = ReviewMarks(groups: [])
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
