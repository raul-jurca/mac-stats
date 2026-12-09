import Foundation

/// The latest value of every metric, with the fractions that drive the bars and the
/// localized text shown next to them. Built from the `Store`.
public struct MetricValues: Equatable, Sendable {
    public var cpu: CPUUsage?
    public var memory: MemoryUsage?
    public var gpu: GPUUsage?
    public var battery: BatteryStatus?
    public var storage: StorageUsage?
    public var network: NetworkRate?
    public var sensors: SensorReadings?
    public var unavailable: Set<Metric> = []

    public enum Availability: Equatable, Sendable { case available, waiting, unavailable }

    /// "Waiting" until the first reading; "unavailable" when this Mac does not provide the value
    /// (no battery, no fans, sensors blocked), so the interface can say so instead of a dash forever.
    public func availability(_ metric: Metric) -> Availability {
        let present = switch metric {
        case .cpu: cpu != nil
        case .memory: memory != nil
        case .gpu: gpu != nil
        case .battery: battery != nil
        case .storage: storage != nil
        case .network: network != nil
        case .temperature: temperature != nil
        case .fans: fastestFan != nil
        }
        if present { return .available }
        return unavailable.contains(metric) ? .unavailable : .waiting
    }

    public init(cpu: CPUUsage? = nil, memory: MemoryUsage? = nil, gpu: GPUUsage? = nil, battery: BatteryStatus? = nil,
                storage: StorageUsage? = nil, network: NetworkRate? = nil, sensors: SensorReadings? = nil) {
        self.cpu = cpu
        self.memory = memory
        self.gpu = gpu
        self.battery = battery
        self.storage = storage
        self.network = network
        self.sensors = sensors
    }

    /// Bar scale for network throughput: 100 Mbit/s fills the bar.
    static let networkFullScale = 12_500_000.0
    static let placeholder = "—"

    /// The temperature shown as "Temperature": CPU average, else GPU (see phase 0 notes on CPU keys).
    public var temperature: Double? { sensors?.average(.cpu) ?? sensors?.average(.gpu) }
    public var fastestFan: FanReading? { sensors?.fans.max { $0.rpm < $1.rpm } }

    public func fraction(_ metric: Metric) -> Double? {
        let value: Double? = switch metric {
        case .cpu: cpu?.total.total
        case .memory: memory?.fraction
        case .gpu: gpu?.fraction
        case .battery: battery?.fraction
        case .storage: storage?.fraction
        case .network: network.map { ($0.bytesInPerSecond + $0.bytesOutPerSecond) / Self.networkFullScale }
        case .temperature: temperature.map { $0 / 100 }
        case .fans: fastestFan.flatMap { fan in fan.maxRPM.flatMap { $0 > 0 ? fan.rpm / $0 : nil } }
        }
        return value.map { min(max($0, 0), 1) }
    }

    public func text(_ metric: Metric, locale: Locale = .autoupdatingCurrent) -> String {
        switch metric {
        case .cpu, .gpu, .battery:
            return fraction(metric).map { Format.percent($0) } ?? Self.placeholder
        case .memory:
            return memory.map { Format.decimal(Double($0.used) / Format.gibibyte, digits: 1, locale: locale) + " GB" } ?? Self.placeholder
        case .storage:
            return storage.map { Format.decimal(Double($0.used) / Format.gibibyte, digits: 0, locale: locale) + " GB" } ?? Self.placeholder
        case .network:
            return network.map {
                Format.decimal(($0.bytesInPerSecond + $0.bytesOutPerSecond) / Format.mebibyte, digits: 1, locale: locale) + " MB/s"
            } ?? Self.placeholder
        case .temperature:
            return temperature.map(Format.celsius) ?? Self.placeholder
        case .fans:
            return fastestFan.map { Format.decimal($0.rpm, digits: 0, locale: locale) + " rpm" } ?? Self.placeholder
        }
    }

    public struct MenuBarItem: Equatable, Sendable, Identifiable {
        public var metric: Metric
        public var short: String
        public var percent: String
        public var id: Metric { metric }
    }

    /// Items for the status bar, in the design's order; "—" until a value arrives.
    public func menuBarItems(_ prefs: Preferences) -> [MenuBarItem] {
        prefs.orderedMenuBar.map { metric in
            MenuBarItem(metric: metric, short: metric.shortLabel,
                        percent: fraction(metric).map { Format.percent($0) } ?? Self.placeholder)
        }
    }
}

extension MetricValues {
    public struct InfoBarItem: Equatable, Sendable, Identifiable {
        public var metric: Metric
        public var text: String
        public var fraction: Double?
        public var id: Metric { metric }
    }

    /// The window's info bar: the chosen metrics in the design's order, each with value and bar.
    public func infoBarItems(_ prefs: Preferences, locale: Locale = .autoupdatingCurrent) -> [InfoBarItem] {
        prefs.orderedWindowBar.map { InfoBarItem(metric: $0, text: text($0, locale: locale), fraction: fraction($0)) }
    }
}

extension ProcessSnapshot {
    public var totalProcessCount: Int { processes.count + unreadableCount }
}

extension Metric {
    /// Status bar abbreviation (not translated: the same in Romanian and English).
    public var shortLabel: String {
        switch self {
        case .cpu: "CPU"
        case .memory: "RAM"
        case .gpu: "GPU"
        case .storage: "SSD"
        case .battery: "BAT"
        case .network: "NET"
        case .temperature: "TMP"
        case .fans: "FAN"
        }
    }
}

extension Store {
    public var values: MetricValues {
        var values = MetricValues(cpu: cpu, memory: memory, gpu: gpu, battery: battery, storage: storage, network: network, sensors: sensors)
        values.unavailable = unavailable
        return values
    }
}
