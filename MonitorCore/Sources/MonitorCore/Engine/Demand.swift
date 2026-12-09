/// A value the user can choose to display, in the info bar or the menu bar.
public enum Metric: String, CaseIterable, Codable, Sendable, Hashable {
    case cpu, memory, gpu, temperature, battery, network, storage, fans

    /// Info bar default: the first five (plan, section 3).
    public static let defaultWindowBar: Set<Metric> = [.cpu, .memory, .gpu, .temperature, .battery]
    /// Menu bar default (plan, section 3).
    public static let defaultMenuBar: Set<Metric> = [.cpu, .memory, .battery]
    /// What the menu bar can show at all.
    public static let menuBarChoices: Set<Metric> = [.cpu, .memory, .gpu, .storage, .battery]
    /// Order of the menu bar items and toggles, as in the design.
    public static let menuBarOrder: [Metric] = [.cpu, .memory, .gpu, .storage, .battery]

    var tier: Tier {
        switch self {
        case .cpu, .memory, .network: .fast
        case .battery, .storage, .gpu: .slow
        case .temperature, .fans: .sensors
        }
    }
}

public enum WindowState: Sendable, Equatable {
    case closed, hidden, visible
}

/// What is on screen right now; the scheduler reads only what this needs.
public struct Demand: Equatable, Sendable {
    public var menuBar: Set<Metric>
    public var window: WindowState
    public var windowBar: Set<Metric>
    public var pauseWhenHidden: Bool

    public init(menuBar: Set<Metric>, window: WindowState, windowBar: Set<Metric>, pauseWhenHidden: Bool) {
        self.menuBar = menuBar
        self.window = window
        self.windowBar = windowBar
        self.pauseWhenHidden = pauseWhenHidden
    }

    /// The window's data is needed while it is visible, or while hidden if the user turned pause off.
    var windowActive: Bool {
        window == .visible || (window == .hidden && !pauseWhenHidden)
    }
}

public enum Tier: Sendable, Hashable, CaseIterable {
    case fast, slow, sensors, processes
}

public enum FastInterval: Int, Sendable, CaseIterable, Codable {
    case one = 1, two = 2, five = 5
    public var duration: Duration { .seconds(rawValue) }
}

/// Which tiers run and how often, for a given demand (plan, section 4, sampling tiers).
public struct SchedulePlan: Equatable, Sendable {
    public static let slowInterval: Duration = .seconds(15)

    public let intervals: [Tier: Duration]
    /// Metrics to actually read; samplers skip the rest.
    public let metrics: Set<Metric>

    public init(demand: Demand, fastInterval: FastInterval) {
        var metrics = demand.menuBar
        if demand.windowActive {
            metrics.formUnion(demand.windowBar)
            metrics.formUnion([.cpu, .memory]) // the details panel always shows these
        }
        var intervals: [Tier: Duration] = [:]
        let tiers = Set(metrics.map(\.tier))
        if tiers.contains(.fast) { intervals[.fast] = fastInterval.duration }
        if tiers.contains(.slow) { intervals[.slow] = Self.slowInterval }
        if tiers.contains(.sensors) { intervals[.sensors] = fastInterval == .five ? .seconds(10) : .seconds(5) }
        if demand.windowActive { intervals[.processes] = fastInterval.duration }
        self.intervals = intervals
        self.metrics = metrics
    }

    /// Timer leeway so the system can coalesce wake-ups: 10% of the interval.
    public static func tolerance(for interval: Duration) -> Duration { interval / 10 }
}
