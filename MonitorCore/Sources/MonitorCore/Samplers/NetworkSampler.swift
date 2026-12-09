import Darwin

/// Total network throughput, from the routing sysctl `NET_RT_IFLIST2`, which carries
/// 64-bit counters (`getifaddrs` exposes 32-bit ones that wrap at 4 GB).
public final class NetworkSampler: Sampler {
    private var previous: (counters: [String: InterfaceCounters], time: ContinuousClock.Instant)?

    public init() {}

    public func sample() -> NetworkRate? {
        guard let counters = Self.readCounters() else { return nil }
        let now = ContinuousClock.now
        defer { previous = (counters, now) }
        guard let previous else { return nil }
        let elapsed = previous.time.duration(to: now)
        let seconds = Double(elapsed.components.seconds) + Double(elapsed.components.attoseconds) / 1e18
        return NetworkRate(from: previous.counters, to: counters, seconds: seconds)
    }

    /// Counters per interface, loopback excluded.
    static func readCounters() -> [String: InterfaceCounters]? {
        var mib: [Int32] = [CTL_NET, PF_ROUTE, 0, 0, NET_RT_IFLIST2, 0]
        var length = 0
        guard sysctl(&mib, u_int(mib.count), nil, &length, nil, 0) == 0, length > 0 else { return nil }
        var buffer = [UInt8](repeating: 0, count: length)
        guard sysctl(&mib, u_int(mib.count), &buffer, &length, nil, 0) == 0 else { return nil }

        var result: [String: InterfaceCounters] = [:]
        buffer.withUnsafeBytes { raw in
            var offset = 0
            while offset + MemoryLayout<if_msghdr>.size <= length {
                let header = raw.loadUnaligned(fromByteOffset: offset, as: if_msghdr.self)
                guard header.ifm_msglen > 0 else { break }
                if Int32(header.ifm_type) == RTM_IFINFO2 {
                    let message = raw.loadUnaligned(fromByteOffset: offset, as: if_msghdr2.self)
                    var nameBuffer = [CChar](repeating: 0, count: Int(IF_NAMESIZE))
                    if if_indextoname(UInt32(message.ifm_index), &nameBuffer) != nil {
                        let name = String(decoding: nameBuffer.prefix { $0 != 0 }.map(UInt8.init(bitPattern:)), as: UTF8.self)
                        if (message.ifm_flags & IFF_LOOPBACK) == 0 {
                            result[name] = InterfaceCounters(bytesIn: message.ifm_data.ifi_ibytes,
                                                             bytesOut: message.ifm_data.ifi_obytes)
                        }
                    }
                }
                offset += Int(header.ifm_msglen)
            }
        }
        return result
    }
}
