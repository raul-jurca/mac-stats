import Foundation

public struct FastReading: Equatable, Sendable {
    public var cpu: CPUUsage?
    public var memory: MemoryUsage?
    public var network: NetworkRate?
    /// Metrics this reading tried to read; a nil value among them means "not available here".
    public var requested: Set<Metric>

    public init(cpu: CPUUsage?, memory: MemoryUsage?, network: NetworkRate?, requested: Set<Metric> = []) {
        self.cpu = cpu
        self.memory = memory
        self.network = network
        self.requested = requested
    }
}

public struct SlowReading: Equatable, Sendable {
    public var battery: BatteryStatus?
    public var storage: StorageUsage?
    public var gpu: GPUUsage?
    /// Metrics this reading tried to read; a nil value among them means "not available here".
    public var requested: Set<Metric>

    public init(battery: BatteryStatus?, storage: StorageUsage?, gpu: GPUUsage?, requested: Set<Metric> = []) {
        self.battery = battery
        self.storage = storage
        self.gpu = gpu
        self.requested = requested
    }
}

/// One tier's result, delivered by the scheduler to the store.
public enum Reading: Equatable, Sendable {
    case fast(FastReading)
    case slow(SlowReading)
    case sensors(SensorReadings?)
    case processes(ProcessSnapshot)
}

/// How each tier reads the system. `live()` uses the real samplers; tests inject fakes.
/// Not thread-safe: the scheduler calls these only from its own serial queue.
public struct TierReaders {
    public var fast: (Set<Metric>) -> FastReading
    public var slow: (Set<Metric>) -> SlowReading
    public var sensors: () -> SensorReadings?
    public var processes: () -> ProcessSnapshot?
    /// Called when metrics leave the demand (and with `true` when the process tier stops), so
    /// delta samplers drop their baseline instead of averaging over the paused period.
    public var reset: (_ stoppedMetrics: Set<Metric>, _ processesStopped: Bool) -> Void

    public init(fast: @escaping (Set<Metric>) -> FastReading, slow: @escaping (Set<Metric>) -> SlowReading,
                sensors: @escaping () -> SensorReadings?, processes: @escaping () -> ProcessSnapshot?,
                reset: @escaping (_ stoppedMetrics: Set<Metric>, _ processesStopped: Bool) -> Void = { _, _ in }) {
        self.fast = fast
        self.slow = slow
        self.sensors = sensors
        self.processes = processes
        self.reset = reset
    }

    public static func live() -> TierReaders {
        let cpu = CPUSampler(), memory = MemorySampler(), network = NetworkSampler()
        let battery = BatterySampler(), storage = StorageSampler(), gpu = GPUSampler()
        let sensors = SMCSensorSampler(), processes = ProcessSampler()
        return TierReaders(
            fast: { metrics in
                var cpuUsage = metrics.contains(.cpu) ? cpu.sample() : nil
                var rate = metrics.contains(.network) ? network.sample() : nil
                // Delta samplers have no value on their first read (start or after a reset).
                // Wait briefly and read again so the menu bar is not blank for a whole interval.
                let needsSecondRead = (metrics.contains(.cpu) && cpuUsage == nil) || (metrics.contains(.network) && rate == nil)
                if needsSecondRead {
                    Thread.sleep(forTimeInterval: 0.25)
                    if metrics.contains(.cpu), cpuUsage == nil { cpuUsage = cpu.sample() }
                    if metrics.contains(.network), rate == nil { rate = network.sample() }
                }
                return FastReading(cpu: cpuUsage, memory: metrics.contains(.memory) ? memory.sample() : nil, network: rate,
                                   requested: metrics.filter { $0.tier == .fast })
            },
            slow: { metrics in
                SlowReading(battery: metrics.contains(.battery) ? battery.sample() : nil,
                            storage: metrics.contains(.storage) ? storage.sample() : nil,
                            gpu: metrics.contains(.gpu) ? gpu.sample() : nil,
                            requested: metrics.filter { $0.tier == .slow })
            },
            sensors: { sensors.sample() },
            processes: { processes.sample() },
            reset: { metrics, processesStopped in
                if metrics.contains(.cpu) { cpu.reset() }
                if metrics.contains(.network) { network.reset() }
                if processesStopped { processes.reset() }
            })
    }
}
