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
    var selection: Set<URL> = []

    @ObservationIgnored private var worker: Task<ScanReport, Error>?
    @ObservationIgnored private var activeScan: UUID?
    private var filesByID: [URL: PhotoFile] = [:]
    private var resultOrder: [URL: Int] = [:]

    var focusedFile: PhotoFile? {
        guard let id = selection.min(by: {
            resultOrder[$0, default: .max] < resultOrder[$1, default: .max]
        }) else { return nil }
        return filesByID[id]
    }

    var canStart: Bool { !sources.isEmpty && !isScanning }

    func chooseFolders() {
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
        guard !isScanning else { return }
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
        let publish: @Sendable (ScanProgress) -> Void = { [weak self] update in
            Task { @MainActor in
                guard let self, self.activeScan == scanID else { return }
                self.progress = update
            }
        }
        let task = Task.detached(priority: .userInitiated) {
            try ExactDuplicateScanner().scan(roots: roots, onProgress: publish)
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
        let keptCount = review.mark(selection)
        status = keptCount > 0
            ? "Her grupta en az bir dosya işaretsiz bırakıldı."
            : nil
    }

    func unmarkSelection() {
        review.unmark(selection)
        status = nil
    }

    private func addSources(_ urls: [URL]) {
        guard !isScanning else { return }
        var existing = Set(sources)
        let additions = urls.map(\.standardizedFileURL).filter { existing.insert($0).inserted }
        guard !additions.isEmpty else { return }
        sources.append(contentsOf: additions)
        clearResults()
    }

    private func show(_ report: ScanReport) {
        self.report = report
        review = ReviewMarks(groups: report.groups)
        let files = report.groups.flatMap(\.files)
        filesByID = Dictionary(uniqueKeysWithValues: files.map { ($0.id, $0) })
        resultOrder = Dictionary(uniqueKeysWithValues: files.enumerated().map { ($0.element.id, $0.offset) })
        if let firstResult = files.first { selection = [firstResult.id] }
    }

    private func clearResults() {
        report = nil
        status = nil
        review = ReviewMarks(groups: [])
        selection = []
        filesByID = [:]
        resultOrder = [:]
    }
}
