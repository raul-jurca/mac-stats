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
        case .slow(let slow):
            battery = slow.battery
            storage = slow.storage
            gpu = slow.gpu
        case .sensors(let sensors):
            self.sensors = sensors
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
}
