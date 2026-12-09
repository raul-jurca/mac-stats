public struct FastReading: Equatable, Sendable {
    public var cpu: CPUUsage?
    public var memory: MemoryUsage?
    public var network: NetworkRate?

    public init(cpu: CPUUsage?, memory: MemoryUsage?, network: NetworkRate?) {
        self.cpu = cpu
        self.memory = memory
        self.network = network
    }
}

public struct SlowReading: Equatable, Sendable {
    public var battery: BatteryStatus?
    public var storage: StorageUsage?
    public var gpu: GPUUsage?

    public init(battery: BatteryStatus?, storage: StorageUsage?, gpu: GPUUsage?) {
        self.battery = battery
        self.storage = storage
        self.gpu = gpu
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

    public init(fast: @escaping (Set<Metric>) -> FastReading, slow: @escaping (Set<Metric>) -> SlowReading,
                sensors: @escaping () -> SensorReadings?, processes: @escaping () -> ProcessSnapshot?) {
        self.fast = fast
        self.slow = slow
        self.sensors = sensors
        self.processes = processes
    }

    public static func live() -> TierReaders {
        let cpu = CPUSampler(), memory = MemorySampler(), network = NetworkSampler()
        let battery = BatterySampler(), storage = StorageSampler(), gpu = GPUSampler()
        let sensors = SMCSensorSampler(), processes = ProcessSampler()
        return TierReaders(
            fast: { metrics in
                FastReading(cpu: metrics.contains(.cpu) ? cpu.sample() : nil,
                            memory: metrics.contains(.memory) ? memory.sample() : nil,
                            network: metrics.contains(.network) ? network.sample() : nil)
            },
            slow: { metrics in
                SlowReading(battery: metrics.contains(.battery) ? battery.sample() : nil,
                            storage: metrics.contains(.storage) ? storage.sample() : nil,
                            gpu: metrics.contains(.gpu) ? gpu.sample() : nil)
            },
            sensors: { sensors.sample() },
            processes: { processes.sample() })
    }
}
