import Foundation

/// Limit concurrent reads using observed throughput. Probe one extra reader
/// at a time, backing off on a sustained slowdown or an I/O failure.
struct ReadBudget {
    let limit: Int
    private(set) var width = 1
    private var previousRate: Double?

    init(limit: Int) { self.limit = max(1, limit) }

    static var systemLimit: Int {
        let info = ProcessInfo.processInfo
        if info.thermalState == .critical { return 1 }
        let memoryLimit = Int(info.physicalMemory / (2 * 1_024 * 1_024 * 1_024))
        let powerLimit = info.isLowPowerModeEnabled || info.thermalState == .serious ? 2 : 6
        return max(1, min(memoryLimit, info.activeProcessorCount, powerLimit))
    }

    mutating func adjust(rate: Double, failed: Bool) {
        if failed || rate < (previousRate ?? 0) * 0.8 {
            width = max(1, width / 2)
        } else if rate >= (previousRate ?? 0) * 0.97 {
            width = min(limit, width + 1)
        }
        previousRate = rate
    }
}

func adaptiveReads<Input: Sendable, Output: Sendable>(
    _ jobs: [Input],
    read: @escaping @Sendable (Input) async throws -> Output,
    consume: (Input, Result<Output, Error>) -> Void
) async throws {
    var budget = ReadBudget(limit: ReadBudget.systemLimit)
    try await withThrowingTaskGroup(of: (Int, Result<Output, Error>).self) { group in
        var next = 0, running = 0, samples = 0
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
            samples += 1
            let elapsed = started.duration(to: .now)
            let failed: Bool
            if case .failure = result { failed = true } else { failed = false }
            if failed || samples >= 4 * budget.width || elapsed >= .seconds(2) {
                let seconds = Double(elapsed.components.seconds) + Double(elapsed.components.attoseconds) / 1e18
                budget.adjust(rate: Double(samples) / max(seconds, 0.000001), failed: failed)
                samples = 0
                started = .now
            }
        }
    }
    try Task.checkCancellation()
}
