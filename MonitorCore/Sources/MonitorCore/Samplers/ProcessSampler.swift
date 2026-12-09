import Darwin
import Foundation

/// Per-process processor, memory, energy, disk and threads, from libproc (public).
/// Without root, other users' processes (most system daemons) are unreadable; they are
/// counted in `ProcessSnapshot.unreadableCount` rather than silently dropped.
/// Run only while the window is visible: this is the most expensive sampler.
public final class ProcessSampler: Sampler {
    private struct Identity {
        var start: UInt64
        var name: String
        var path: String
    }

    private var previous: [Int32: ProcessSample] = [:]
    private var previousTime: ContinuousClock.Instant?
    private var identities: [Int32: Identity] = [:]
    private var pidBuffer: [Int32] = []
    private let reader = ProcessReader()
    private let coreCount = ProcessInfo.processInfo.processorCount
    private let totalMemory = ProcessInfo.processInfo.physicalMemory

    public init() {}

    /// Forget the baseline: the next snapshot has zero rates instead of averages over a pause.
    public func reset() {
        previous = [:]
        previousTime = nil
    }

    /// Always returns a snapshot; on the first call every rate is zero.
    public func sample() -> ProcessSnapshot? {
        let pids = listPids()
        let now = ContinuousClock.now
        let seconds = previousTime.map { Self.seconds($0.duration(to: now)) } ?? 0

        var current: [Int32: ProcessSample] = [:]
        current.reserveCapacity(pids.count)
        var usages: [ProcessUsage] = []
        usages.reserveCapacity(pids.count)
        var unreadable = 0
        for pid in pids where pid > 0 {
            guard let sample = read(pid: pid) else {
                unreadable += 1
                continue
            }
            current[pid] = sample
            usages.append(ProcessUsage(from: previous[pid], to: sample, seconds: seconds))
        }
        identities = identities.filter { current[$0.key] != nil }
        previous = current
        previousTime = now
        return ProcessSnapshot(processes: usages,
                               apps: AppGrouping.group(usages, coreCount: coreCount, totalMemory: totalMemory),
                               unreadableCount: unreadable)
    }

    private func listPids() -> [Int32] {
        let needed = proc_listallpids(nil, 0)
        guard needed > 0 else { return [] }
        let capacity = Int(needed) + 64 // processes may start between the two calls
        if pidBuffer.count < capacity { pidBuffer = [Int32](repeating: 0, count: capacity) }
        let count = pidBuffer.withUnsafeMutableBytes {
            proc_listallpids($0.baseAddress, Int32($0.count))
        }
        return count > 0 ? Array(pidBuffer.prefix(Int(count))) : []
    }

    private func read(pid: Int32) -> ProcessSample? {
        reader.read(pid: pid) { start in identity(pid: pid, start: start) }
    }

    /// Name and path are looked up once per process lifetime (keyed by start time), not every tick.
    private func identity(pid: Int32, start: UInt64) -> (name: String, path: String) {
        if let cached = identities[pid], cached.start == start { return (cached.name, cached.path) }
        var pathBuffer = [CChar](repeating: 0, count: Int(MAXPATHLEN) * 4)
        let pathLength = proc_pidpath(pid, &pathBuffer, UInt32(pathBuffer.count))
        let path = pathLength > 0 ? String(nulTerminated: pathBuffer) : ""
        var name = path.split(separator: "/").last.map(String.init) ?? ""
        if name.isEmpty {
            var nameBuffer = [CChar](repeating: 0, count: Int(MAXCOMLEN) * 2 + 1)
            if proc_name(pid, &nameBuffer, UInt32(nameBuffer.count)) > 0 { name = String(nulTerminated: nameBuffer) }
        }
        let identity = Identity(start: start, name: name.isEmpty ? "pid \(pid)" : name, path: path)
        identities[pid] = identity
        return (identity.name, identity.path)
    }

    static func seconds(_ duration: Duration) -> Double {
        Double(duration.components.seconds) + Double(duration.components.attoseconds) / 1e18
    }
}

/// Reads one process's counters from libproc.
struct ProcessReader {
    private let timebase: mach_timebase_info_data_t = {
        var info = mach_timebase_info_data_t()
        mach_timebase_info(&info)
        return info
    }()

    /// `identify` receives the process start time and returns its name and path (callers cache it).
    func read(pid: Int32, identify: (UInt64) -> (name: String, path: String)) -> ProcessSample? {
        var usage = rusage_info_v6()
        let ok = withUnsafeMutablePointer(to: &usage) {
            $0.withMemoryRebound(to: rusage_info_t?.self, capacity: 1) {
                proc_pid_rusage(pid, RUSAGE_INFO_V6, $0)
            }
        }
        guard ok == 0 else { return nil }
        let identity = identify(usage.ri_proc_start_abstime)
        var task = proc_taskinfo()
        let taskSize = Int32(MemoryLayout<proc_taskinfo>.stride)
        let threads = proc_pidinfo(pid, PROC_PIDTASKINFO, 0, &task, taskSize) == taskSize ? Int(task.pti_threadnum) : 0
        let cpuTicks = usage.ri_user_time + usage.ri_system_time
        return ProcessSample(
            pid: pid, name: identity.name, path: identity.path,
            cpuTimeNs: MachTime.nanoseconds(ticks: cpuTicks, numer: timebase.numer, denom: timebase.denom),
            footprint: usage.ri_phys_footprint, threads: threads,
            diskBytesRead: usage.ri_diskio_bytesread, diskBytesWritten: usage.ri_diskio_byteswritten,
            energyNJ: usage.ri_energy_nj, startTime: usage.ri_proc_start_abstime)
    }
}
