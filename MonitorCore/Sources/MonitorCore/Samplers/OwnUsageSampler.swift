import Darwin
import Foundation

/// The monitor's own processor, memory and energy use, for the "Monitor footprint" card.
/// One libproc call per read.
public final class OwnUsageSampler: Sampler {
    private let reader = ProcessReader()
    private let pid = getpid()
    private let name = ProcessInfo.processInfo.processName
    private var previous: (sample: ProcessSample, time: ContinuousClock.Instant)?

    public init() {}

    /// Rates are zero on the first call.
    public func sample() -> ProcessUsage? {
        guard let current = reader.read(pid: pid, identify: { _ in (name, "") }) else { return nil }
        let now = ContinuousClock.now
        defer { previous = (current, now) }
        let seconds = previous.map { ProcessSampler.seconds($0.time.duration(to: now)) } ?? 0
        return ProcessUsage(from: previous?.sample, to: current, seconds: seconds)
    }
}
