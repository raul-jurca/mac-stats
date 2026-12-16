/// Cumulative scheduler ticks since boot, for one core or summed over all cores.
public struct CPUTicks: Equatable, Sendable {
    public var user: UInt64
    public var system: UInt64
    public var idle: UInt64
    public var nice: UInt64

    public init(user: UInt64, system: UInt64, idle: UInt64, nice: UInt64) {
        self.user = user
        self.system = system
        self.idle = idle
        self.nice = nice
    }

    public static let zero = CPUTicks(user: 0, system: 0, idle: 0, nice: 0)

    static func + (lhs: CPUTicks, rhs: CPUTicks) -> CPUTicks {
        CPUTicks(user: lhs.user + rhs.user, system: lhs.system + rhs.system,
                 idle: lhs.idle + rhs.idle, nice: lhs.nice + rhs.nice)
    }
}

/// Processor load between two tick samples, as fractions 0...1. `user` includes nice time.
public struct CPULoad: Equatable, Sendable {
    public var user: Double
    public var system: Double
    public var total: Double { user + system }

    public init(user: Double, system: Double) {
        self.user = user
        self.system = system
    }

    public init(from a: CPUTicks, to b: CPUTicks) {
        guard b.user >= a.user, b.system >= a.system, b.idle >= a.idle, b.nice >= a.nice else {
            self.init(user: 0, system: 0)
            return
        }
        let user = Double(b.user - a.user + b.nice - a.nice)
        let system = Double(b.system - a.system)
        let all = user + system + Double(b.idle - a.idle)
        guard all > 0 else {
            self.init(user: 0, system: 0)
            return
        }
        self.init(user: user / all, system: system / all)
    }
}

public struct CPUUsage: Equatable, Sendable {
    public var total: CPULoad
    public var cores: [CPULoad]

    public init(total: CPULoad, cores: [CPULoad]) {
        self.total = total
        self.cores = cores
    }
}
