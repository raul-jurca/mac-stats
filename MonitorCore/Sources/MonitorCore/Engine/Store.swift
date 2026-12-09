import Observation

/// Latest values plus a short in-memory history. All values are Equatable, and `@Observable`
/// (Swift 6.2+) does not notify when an assignment leaves a value unchanged, so views redraw
/// only when what they show changed (covered by StoreTests). Nothing is written to disk.
@MainActor @Observable
public final class Store {
    public private(set) var cpu: CPUUsage?
    public private(set) var memory: MemoryUsage?
    public private(set) var network: NetworkRate?
    public private(set) var battery: BatteryStatus?
    public private(set) var storage: StorageUsage?
    public private(set) var gpu: GPUUsage?
    public private(set) var sensors: SensorReadings?
    public private(set) var processes: ProcessSnapshot?
    /// Metrics that were read and came back empty: this Mac does not provide them.
    public private(set) var unavailable: Set<Metric> = []

    public private(set) var cpuHistory: RingBuffer<Double>
    public private(set) var memoryHistory: RingBuffer<Double>
    /// Busy cores per app id, for the processor history in the details panel.
    public private(set) var appCPUHistory: [String: RingBuffer<Double>] = [:]

    private let historyLength: Int

    /// 120 samples = 2 minutes at the 1 s interval.
    public init(historyLength: Int = 120) {
        self.historyLength = historyLength
        cpuHistory = RingBuffer(capacity: historyLength)
        memoryHistory = RingBuffer(capacity: historyLength)
    }

    public func apply(_ reading: Reading) {
        switch reading {
        case .fast(let fast):
            cpu = fast.cpu
            memory = fast.memory
            network = fast.network
            if let cpu = fast.cpu { cpuHistory.append(cpu.total.total) }
            if let memory = fast.memory { memoryHistory.append(memory.fraction) }
            track(fast.requested, present: [.cpu: fast.cpu != nil, .memory: fast.memory != nil, .network: fast.network != nil])
        case .slow(let slow):
            battery = slow.battery
            storage = slow.storage
            gpu = slow.gpu
            track(slow.requested, present: [.battery: slow.battery != nil, .storage: slow.storage != nil, .gpu: slow.gpu != nil])
        case .sensors(let sensors):
            self.sensors = sensors
            track([.temperature, .fans], present: [.temperature: !(sensors?.temperatures.isEmpty ?? true),
                                                  .fans: !(sensors?.fans.isEmpty ?? true)])
        case .processes(let snapshot):
            processes = snapshot
            var histories: [String: RingBuffer<Double>] = [:]
            for app in snapshot.apps {
                var history = appCPUHistory[app.id] ?? RingBuffer(capacity: historyLength)
                history.append(app.cpuCores)
                histories[app.id] = history
            }
            appCPUHistory = histories
        }
    }

    private func track(_ requested: Set<Metric>, present: [Metric: Bool]) {
        var next = unavailable
        for metric in requested {
            if present[metric] == true { next.remove(metric) } else { next.insert(metric) }
        }
        unavailable = next
    }
}
