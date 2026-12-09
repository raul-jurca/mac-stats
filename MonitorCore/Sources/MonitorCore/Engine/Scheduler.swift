import Dispatch
import Foundation

/// Runs one timer per active tier on a single low-priority serial queue and hands each
/// reading to `sink` on that queue. Tiers nobody is looking at have no timer at all.
/// All mutable state is confined to `queue`, hence `@unchecked Sendable`.
public final class Scheduler: @unchecked Sendable {
    private let queue = DispatchQueue(label: "monitor.scheduler", qos: .utility)
    private let readers: TierReaders
    private let sink: @Sendable (Reading) -> Void
    private let timeScale: Double
    private var timers: [Tier: (interval: Duration, source: DispatchSourceTimer)] = [:]
    private var metrics: Set<Metric> = []

    /// `timeScale` shrinks every interval; only tests change it.
    public init(readers: TierReaders = .live(), timeScale: Double = 1, sink: @escaping @Sendable (Reading) -> Void) {
        self.readers = readers
        self.timeScale = timeScale
        self.sink = sink
    }

    deinit {
        for timer in timers.values { timer.source.cancel() }
    }

    public func update(_ demand: Demand, fastInterval: FastInterval) {
        let plan = SchedulePlan(demand: demand, fastInterval: fastInterval)
        queue.async { self.apply(plan) }
    }

    /// Cancels every timer and waits for a reading in progress to finish. Do not call it from `sink`.
    public func stop() {
        dispatchPrecondition(condition: .notOnQueue(queue))
        queue.sync {
            for timer in timers.values { timer.source.cancel() }
            timers.removeAll()
        }
    }

    private func apply(_ plan: SchedulePlan) {
        let previousMetrics = metrics
        let processesWereRunning = timers[.processes] != nil
        metrics = plan.metrics

        let stopped = previousMetrics.subtracting(plan.metrics)
        let processesStopped = processesWereRunning && plan.intervals[.processes] == nil
        if !stopped.isEmpty || processesStopped { readers.reset(stopped, processesStopped) }

        for (tier, timer) in timers where plan.intervals[tier] != timer.interval {
            timer.source.cancel()
            timers[tier] = nil
        }
        // A metric that joins a tier whose timer keeps running is read now, not a full interval later.
        let added = plan.metrics.subtracting(previousMetrics)
        for tier in Set(added.map(\.tier)) where timers[tier] != nil { read(tier) }
        for (tier, interval) in plan.intervals where timers[tier] == nil {
            timers[tier] = (interval, makeTimer(tier: tier, interval: interval))
        }
    }

    private func makeTimer(tier: Tier, interval: Duration) -> DispatchSourceTimer {
        let source = DispatchSource.makeTimerSource(queue: queue)
        func nanoseconds(_ d: Duration) -> Int {
            Int((Double(d.components.seconds) * 1e9 + Double(d.components.attoseconds) / 1e9) * timeScale)
        }
        source.schedule(deadline: .now(), repeating: .nanoseconds(nanoseconds(interval)),
                        leeway: .nanoseconds(nanoseconds(SchedulePlan.tolerance(for: interval))))
        source.setEventHandler { [weak self] in self?.read(tier) }
        source.resume()
        return source
    }

    private func read(_ tier: Tier) {
        switch tier {
        case .fast: sink(.fast(readers.fast(metrics)))
        case .slow: sink(.slow(readers.slow(metrics)))
        case .sensors: sink(.sensors(readers.sensors()))
        case .processes: if let snapshot = readers.processes() { sink(.processes(snapshot)) }
        }
    }
}
