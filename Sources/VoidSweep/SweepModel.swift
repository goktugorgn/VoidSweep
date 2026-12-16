import AppKit
import Observation
import VoidSweepCore

@MainActor
@Observable
final class SweepModel {
    private(set) var sources: [URL] = []
    private(set) var report: ScanReport?
    private(set) var progress: ScanProgress?
    private(set) var isScanning = false
    private(set) var isCancelling = false
    private(set) var status: String?
    private(set) var review = ReviewMarks(groups: [])
    private(set) var cleanupStatus: String?
    private(set) var cleanupIssues: [ScanIssue] = []
    private(set) var history: [CleanupBatch] = []
    private(set) var historyError: String?
    private(set) var cleanupActivity: CleanupActivity?
    private(set) var recycleFolder = UserDefaults.standard.string(forKey: "nasRecycleFolder")
        .map { URL(filePath: $0, directoryHint: .isDirectory) }
    var selection: Set<URL> = []

    @ObservationIgnored private var worker: Task<ScanReport, Error>?
    @ObservationIgnored private var activeScan: UUID?
    @ObservationIgnored private let cleanup = CleanupService()
    private var scanReport: ScanReport?
    private var movedFromScan: Set<URL> = []
    private var filesByID: [URL: PhotoFile] = [:]
    private var resultOrder: [URL: Int] = [:]

    var focusedFile: PhotoFile? {
        guard let id = selection.min(by: {
            resultOrder[$0, default: .max] < resultOrder[$1, default: .max]
        }) else { return nil }
        return filesByID[id]
    }

    var isBusy: Bool { isScanning || cleanupActivity != nil }
    var canStart: Bool { !sources.isEmpty && !isBusy }
    var canMove: Bool { !review.marked.isEmpty && !isBusy }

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

    func startScan() {
        guard canStart else { return }
        clearResults()
        isScanning = true
        let scanID = UUID()
        activeScan = scanID
        let roots = sources
        let recycleFolder = recycleFolder
        let publish: @Sendable (ScanProgress) -> Void = { [weak self] update in
            Task { @MainActor in
                guard let self, self.activeScan == scanID else { return }
                self.progress = update
            }
        }
        let task = Task.detached(priority: .userInitiated) {
            try ExactDuplicateScanner().scan(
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
                self.show(report)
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

    func markSelection() {
        guard !isBusy else { return }
        let keptCount = review.mark(selection)
        status = keptCount > 0
            ? "Her grupta en az bir dosya işaretsiz bırakıldı."
            : nil
    }

    func unmarkSelection() {
        guard !isBusy else { return }
        review.unmark(selection)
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

    func setRecycleFolder(_ url: URL?) {
        recycleFolder = url?.standardizedFileURL
        UserDefaults.standard.set(recycleFolder?.path, forKey: "nasRecycleFolder")
    }

    func undo(_ batch: CleanupBatch) {
        guard !isBusy else { return }
        runCleanup(.undoing) { cleanup in
            try await cleanup.undo(batchID: batch.id)
        }
    }

    func loadHistory() async {
        do {
            history = try await cleanup.history()
            historyError = nil
        } catch {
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
        let needsRescan = activity == .undoing && scanReport != nil
            && !result.completed.isSubset(of: movedFromScan)
        if !result.completed.isEmpty {
            switch activity {
            case .moving:
                movedFromScan.formUnion(result.completed)
            case .undoing:
                movedFromScan.subtract(result.completed)
                scanReport = scanReport?.refreshingFiles(from: result)
            }
            if let scanReport {
                show(scanReport.excluding(movedFromScan), keepingReview: true)
            }
        }
        cleanupIssues = result.issues
        let count = result.completed.count.formatted()
        let action = activity == .moving ? "taşındı" : "geri alındı"
        let failure = cleanupIssues.isEmpty ? "" : " · \(cleanupIssues.count.formatted()) sorun"
        let rescan = needsRescan ? " · Sonuçları güncellemek için yeniden tara" : ""
        cleanupStatus = "\(count) dosya \(action)\(failure)\(rescan)"
    }

    private func addSources(_ urls: [URL]) {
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
        review = ReviewMarks(groups: report.groups)
        review.mark(previousMarks)
        let files = report.groups.flatMap(\.files)
        filesByID = Dictionary(uniqueKeysWithValues: files.map { ($0.id, $0) })
        resultOrder = Dictionary(uniqueKeysWithValues: files.enumerated().map { ($0.element.id, $0.offset) })
        selection.formIntersection(filesByID.keys)
        if selection.isEmpty, let firstResult = files.first { selection = [firstResult.id] }
    }

    private func clearResults() {
        report = nil
        scanReport = nil
        movedFromScan = []
        status = nil
        cleanupStatus = nil
        cleanupIssues = []
        review = ReviewMarks(groups: [])
        selection = []
        filesByID = [:]
        resultOrder = [:]
    }
}

enum CleanupActivity {
    case moving
    case undoing

    var title: String {
        switch self {
        case .moving: "Dosyalar taşınıyor…"
        case .undoing: "Dosyalar geri alınıyor…"
        }
    }
}
