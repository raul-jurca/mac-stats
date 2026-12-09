/// Startup volume capacity in bytes.
public struct StorageUsage: Equatable, Sendable {
    public var total: UInt64
    public var available: UInt64
    public var used: UInt64 { total > available ? total - available : 0 }
    public var fraction: Double { total == 0 ? 0 : Double(used) / Double(total) }

    public init(total: UInt64, available: UInt64) {
        self.total = total
        self.available = available
    }
}
