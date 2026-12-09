/// Cumulative byte counters for one network interface.
public struct InterfaceCounters: Equatable, Sendable {
    public var bytesIn: UInt64
    public var bytesOut: UInt64

    public init(bytesIn: UInt64, bytesOut: UInt64) {
        self.bytesIn = bytesIn
        self.bytesOut = bytesOut
    }
}

/// Total throughput across interfaces between two counter samples.
public struct NetworkRate: Equatable, Sendable {
    public var bytesInPerSecond: Double
    public var bytesOutPerSecond: Double

    public init(bytesInPerSecond: Double, bytesOutPerSecond: Double) {
        self.bytesInPerSecond = bytesInPerSecond
        self.bytesOutPerSecond = bytesOutPerSecond
    }

    /// Interfaces that appear only in `after` have no baseline and are skipped;
    /// a counter that went down (interface reset) contributes zero.
    public init(from before: [String: InterfaceCounters], to after: [String: InterfaceCounters], seconds: Double) {
        guard seconds > 0 else {
            self.init(bytesInPerSecond: 0, bytesOutPerSecond: 0)
            return
        }
        var bytesIn: UInt64 = 0
        var bytesOut: UInt64 = 0
        for (name, now) in after {
            guard let then = before[name] else { continue }
            if now.bytesIn >= then.bytesIn { bytesIn += now.bytesIn - then.bytesIn }
            if now.bytesOut >= then.bytesOut { bytesOut += now.bytesOut - then.bytesOut }
        }
        self.init(bytesInPerSecond: Double(bytesIn) / seconds, bytesOutPerSecond: Double(bytesOut) / seconds)
    }
}
