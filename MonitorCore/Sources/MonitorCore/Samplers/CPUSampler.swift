import Darwin

/// Per-core and total processor load, from `host_processor_info` (Mach, public).
public final class CPUSampler: Sampler {
    private var previous: [CPUTicks]?

    public init() {}

    /// Forget the baseline, so the next call starts a fresh interval instead of averaging over a pause.
    public func reset() { previous = nil }

    public func sample() -> CPUUsage? {
        guard let current = Self.readTicks() else { return nil }
        defer { previous = current }
        guard let previous, previous.count == current.count else { return nil }
        let cores = zip(previous, current).map { CPULoad(from: $0, to: $1) }
        let total = CPULoad(from: previous.reduce(.zero, +), to: current.reduce(.zero, +))
        return CPUUsage(total: total, cores: cores)
    }

    static func readTicks() -> [CPUTicks]? {
        var cpuCount: natural_t = 0
        var info: processor_info_array_t?
        var infoCount: mach_msg_type_number_t = 0
        let result = host_processor_info(mach_host_self(), PROCESSOR_CPU_LOAD_INFO, &cpuCount, &info, &infoCount)
        guard result == KERN_SUCCESS, let info else { return nil }
        defer {
            vm_deallocate(mach_task_self_, vm_address_t(UInt(bitPattern: info)),
                          vm_size_t(Int(infoCount) * MemoryLayout<integer_t>.stride))
        }
        let states = Int(CPU_STATE_MAX)
        return (0..<Int(cpuCount)).map { cpu in
            let base = cpu * states
            func ticks(_ state: Int32) -> UInt64 { UInt64(UInt32(bitPattern: info[base + Int(state)])) }
            return CPUTicks(user: ticks(CPU_STATE_USER), system: ticks(CPU_STATE_SYSTEM),
                            idle: ticks(CPU_STATE_IDLE), nice: ticks(CPU_STATE_NICE))
        }
    }
}
