import Darwin

/// Total network throughput, from the routing sysctl `NET_RT_IFLIST2`, which carries
/// 64-bit counters (`getifaddrs` exposes 32-bit ones that wrap at 4 GB).
public final class NetworkSampler: Sampler {
    private var previous: (counters: [String: InterfaceCounters], time: ContinuousClock.Instant)?

    public init() {}

    /// Forget the baseline, so the next call starts a fresh interval instead of averaging over a pause.
    public func reset() { previous = nil }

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
                let messageEnd = offset + Int(header.ifm_msglen)
                let nameOffset = offset + MemoryLayout<if_msghdr2>.size
                // The link-level address (sockaddr_dl) that follows the header carries the name,
                // which avoids one if_indextoname call (a getifaddrs walk) per interface per tick.
                if Int32(header.ifm_type) == RTM_IFINFO2, messageEnd <= length,
                   nameOffset + MemoryLayout<sockaddr_dl>.size <= messageEnd {
                    let message = raw.loadUnaligned(fromByteOffset: offset, as: if_msghdr2.self)
                    let link = raw.loadUnaligned(fromByteOffset: nameOffset, as: sockaddr_dl.self)
                    let nameStart = nameOffset + MemoryLayout.offset(of: \sockaddr_dl.sdl_data)!
                    let nameLength = Int(link.sdl_nlen)
                    if (message.ifm_flags & IFF_LOOPBACK) == 0, Int32(link.sdl_family) == AF_LINK,
                       nameLength > 0, nameStart + nameLength <= messageEnd {
                        let name = String(decoding: UnsafeRawBufferPointer(rebasing: raw[nameStart..<nameStart + nameLength]),
                                          as: UTF8.self)
                        result[name] = InterfaceCounters(bytesIn: message.ifm_data.ifi_ibytes,
                                                         bytesOut: message.ifm_data.ifi_obytes)
                    }
                }
                offset += Int(header.ifm_msglen)
            }
        }
        return result
    }
}
