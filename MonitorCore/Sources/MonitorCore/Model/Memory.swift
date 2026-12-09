/// Raw page counts from the VM statistics.
public struct VMPageCounts: Equatable, Sendable {
    public var pageSize: UInt64
    public var internalPages: UInt64
    public var purgeable: UInt64
    public var external: UInt64
    public var wired: UInt64
    public var compressor: UInt64
    public var free: UInt64

    public init(pageSize: UInt64, internalPages: UInt64, purgeable: UInt64, external: UInt64,
                wired: UInt64, compressor: UInt64, free: UInt64) {
        self.pageSize = pageSize
        self.internalPages = internalPages
        self.purgeable = purgeable
        self.external = external
        self.wired = wired
        self.compressor = compressor
        self.free = free
    }
}

/// Memory use in bytes, computed the way Activity Monitor shows it.
public struct MemoryUsage: Equatable, Sendable {
    public var total: UInt64
    public var app: UInt64
    public var wired: UInt64
    public var compressed: UInt64
    public var cached: UInt64
    public var used: UInt64 { app + wired + compressed }
    public var fraction: Double { total == 0 ? 0 : Double(used) / Double(total) }

    public init(pages p: VMPageCounts, totalBytes: UInt64) {
        total = totalBytes
        app = (p.internalPages > p.purgeable ? p.internalPages - p.purgeable : 0) * p.pageSize
        wired = p.wired * p.pageSize
        compressed = p.compressor * p.pageSize
        cached = (p.external + p.purgeable) * p.pageSize
    }
}
