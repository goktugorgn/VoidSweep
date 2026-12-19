import Foundation

/// Limit concurrent reads using observed throughput. Probe one extra reader
/// at a time, backing off on a sustained slowdown or an I/O failure.
struct ReadBudget {
    enum Workload { case digest, visual }

    let limit: Int
    let workload: Workload
    private(set) var width = 1
    private var previousRate: Double?

    private var slowWindow = false

    init(limit: Int, workload: Workload = .digest) {
        self.limit = max(1, limit)
        self.workload = workload
    }

    static var systemLimit: Int {
        let info = ProcessInfo.processInfo
        if info.thermalState == .critical { return 1 }
        let memoryLimit = Int(info.physicalMemory / (2 * 1_024 * 1_024 * 1_024))
        let powerLimit = info.isLowPowerModeEnabled || info.thermalState == .serious ? 2 : 6
        return max(1, min(memoryLimit, info.activeProcessorCount, powerLimit))
    }

    mutating func adjust(rate: Double, failed: Bool, allReused: Bool = false) {
        // An entire window of hits is metadata validation, not media decoding.
        // Do not use its high throughput as the baseline for the next miss.
        if allReused && !failed {
            width = min(limit, width * 2)
            previousRate = nil
            slowWindow = false
            return
        }
        let slower = rate < (previousRate ?? 0) * 0.8
        // A video seek can cost more than several stills. Confirm the drop
        // against the same baseline before reducing visual concurrency.
        if workload == .visual && slower && !failed && !slowWindow {
            slowWindow = true
            return
        }
        slowWindow = false
        if failed || slower {
            width = max(1, width / 2)
        } else if workload == .visual || rate >= (previousRate ?? 0) * 0.97 {
            width = min(limit, width + 1)
        }
        previousRate = rate
    }
}

func adaptiveReads<Input: Sendable, Output: Sendable>(
    _ jobs: [Input], workload: ReadBudget.Workload = .digest,
    isReused: (Output) -> Bool,
    read: @escaping @Sendable (Input) async throws -> Output,
    consume: (Input, Result<Output, Error>) -> Void
) async throws {
    var budget = ReadBudget(limit: ReadBudget.systemLimit, workload: workload)
    try await withThrowingTaskGroup(of: (Int, Result<Output, Error>).self) { group in
        var next = 0, running = 0, samples = 0, reused = 0
        var started = ContinuousClock.now
        while running > 0 || next < jobs.count {
            try Task.checkCancellation()
            while running < budget.width && next < jobs.count {
                let i = next, job = jobs[i]
                group.addTask {
                    try Task.checkCancellation()
                    do { return (i, .success(try await read(job))) }
                    catch is CancellationError { throw CancellationError() }
                    catch { return (i, .failure(error)) }
                }
                running += 1
                next += 1
            }
            guard let (i, result) = try await group.next() else { break }
            running -= 1
            try Task.checkCancellation()
            consume(jobs[i], result)
            if case .success(let value) = result, isReused(value) { reused += 1 }
            samples += 1
            let elapsed = started.duration(to: .now)
            let failed: Bool
            if case .failure = result { failed = true } else { failed = false }
            let minimum = workload == .visual ? 2 * budget.width : 1
            if failed || samples >= 4 * budget.width || (samples >= minimum && elapsed >= .seconds(2)) {
                let seconds = Double(elapsed.components.seconds) + Double(elapsed.components.attoseconds) / 1e18
                budget.adjust(rate: Double(samples) / max(seconds, 0.000001),
                              failed: failed, allReused: reused == samples)
                samples = 0
                reused = 0
                started = .now
            }
        }
    }
    try Task.checkCancellation()
}
