/// Cumulative counters for one process at one moment, as read from libproc.
public struct ProcessSample: Equatable, Sendable {
    public var pid: Int32
    public var name: String
    public var path: String
    public var cpuTimeNs: UInt64
    public var footprint: UInt64
    public var threads: Int
    public var diskBytesRead: UInt64
    public var diskBytesWritten: UInt64
    public var energyNJ: UInt64
    /// Process start time (mach absolute); tells a reused pid apart from the original process.
    public var startTime: UInt64

    public init(pid: Int32, name: String, path: String, cpuTimeNs: UInt64, footprint: UInt64, threads: Int,
                diskBytesRead: UInt64, diskBytesWritten: UInt64, energyNJ: UInt64, startTime: UInt64 = 0) {
        self.pid = pid
        self.name = name
        self.path = path
        self.cpuTimeNs = cpuTimeNs
        self.footprint = footprint
        self.threads = threads
        self.diskBytesRead = diskBytesRead
        self.diskBytesWritten = diskBytesWritten
        self.energyNJ = energyNJ
        self.startTime = startTime
    }
}

/// One process's usage over the last interval.
public struct ProcessUsage: Equatable, Sendable, Identifiable {
    public var pid: Int32
    public var name: String
    public var path: String
    /// Busy cores: 1.5 means 150% of one core, as Activity Monitor shows it.
    public var cpuCores: Double
    public var memory: UInt64
    public var threads: Int
    public var diskReadPerSecond: Double
    public var diskWritePerSecond: Double
    public var watts: Double
    public var id: Int32 { pid }

    public init(pid: Int32, name: String, path: String, cpuCores: Double, memory: UInt64, threads: Int,
                diskReadPerSecond: Double = 0, diskWritePerSecond: Double = 0, watts: Double = 0) {
        self.pid = pid
        self.name = name
        self.path = path
        self.cpuCores = cpuCores
        self.memory = memory
        self.threads = threads
        self.diskReadPerSecond = diskReadPerSecond
        self.diskWritePerSecond = diskWritePerSecond
        self.watts = watts
    }

    /// Rates are zero when there is no earlier sample of the same process: a new pid, or a
    /// pid reused by a different program (detected by its start time, a name change or counters going back).
    public init(from previous: ProcessSample?, to current: ProcessSample, seconds: Double) {
        self.init(pid: current.pid, name: current.name, path: current.path, cpuCores: 0,
                  memory: current.footprint, threads: current.threads)
        guard let previous, seconds > 0, previous.startTime == current.startTime, previous.name == current.name,
              current.cpuTimeNs >= previous.cpuTimeNs else { return }
        func rate(_ a: UInt64, _ b: UInt64) -> Double { b >= a ? Double(b - a) / seconds : 0 }
        cpuCores = rate(previous.cpuTimeNs, current.cpuTimeNs) / 1e9
        diskReadPerSecond = rate(previous.diskBytesRead, current.diskBytesRead)
        diskWritePerSecond = rate(previous.diskBytesWritten, current.diskBytesWritten)
        watts = rate(previous.energyNJ, current.energyNJ) / 1e9
    }
}

/// Processes grouped under the app they belong to.
public struct AppUsage: Equatable, Sendable, Identifiable {
    /// Bundle path for apps, executable path for bare processes.
    public var id: String
    public var name: String
    public var bundlePath: String?
    public var pids: [Int32]
    public var cpuCores: Double
    public var memory: UInt64
    public var threads: Int
    public var diskReadPerSecond: Double
    public var diskWritePerSecond: Double
    public var watts: Double
    public var impact: Double
}

public struct ProcessSnapshot: Equatable, Sendable {
    public var processes: [ProcessUsage]
    /// Sorted by impact, highest first.
    public var apps: [AppUsage]
    /// Processes that exist but could not be read (other users' processes, without privileges).
    public var unreadableCount: Int

    public init(processes: [ProcessUsage], apps: [AppUsage], unreadableCount: Int) {
        self.processes = processes
        self.apps = apps
        self.unreadableCount = unreadableCount
    }
}

public enum MachTime {
    public static func nanoseconds(ticks: UInt64, numer: UInt32, denom: UInt32) -> UInt64 {
        guard denom != 0 else { return ticks }
        let product = ticks.multipliedFullWidth(by: UInt64(numer))
        return UInt64(denom).dividingFullWidth(product).quotient
    }
}

public enum AppGrouping {
    /// The outermost `.app` bundle containing the executable, so helper apps nested inside
    /// a main app are counted with it. Nil for executables outside any bundle.
    public static func bundlePath(forExecutable path: String) -> String? {
        guard let range = path.range(of: ".app/") else { return nil }
        return String(path[..<range.lowerBound]) + ".app"
    }

    /// Share of the whole machine: 60% weight on processor, 40% on memory.
    public static func impact(cpuCores: Double, memory: UInt64, coreCount: Int, totalMemory: UInt64) -> Double {
        let cpu = coreCount > 0 ? cpuCores / Double(coreCount) : 0
        let mem = totalMemory > 0 ? Double(memory) / Double(totalMemory) : 0
        return 0.6 * cpu + 0.4 * mem
    }

    public static func group(_ processes: [ProcessUsage], coreCount: Int, totalMemory: UInt64) -> [AppUsage] {
        var apps: [String: AppUsage] = [:]
        for process in processes.sorted(by: { $0.pid < $1.pid }) {
            let bundle = bundlePath(forExecutable: process.path)
            let key = bundle ?? (process.path.isEmpty ? "pid:\(process.pid)" : process.path)
            var app = apps[key] ?? AppUsage(
                id: key, name: bundle.map(displayName(ofBundle:)) ?? process.name, bundlePath: bundle,
                pids: [], cpuCores: 0, memory: 0, threads: 0, diskReadPerSecond: 0, diskWritePerSecond: 0,
                watts: 0, impact: 0)
            app.pids.append(process.pid)
            app.cpuCores += process.cpuCores
            app.memory += process.memory
            app.threads += process.threads
            app.diskReadPerSecond += process.diskReadPerSecond
            app.diskWritePerSecond += process.diskWritePerSecond
            app.watts += process.watts
            apps[key] = app
        }
        return apps.values.map { app in
            var app = app
            app.impact = impact(cpuCores: app.cpuCores, memory: app.memory, coreCount: coreCount, totalMemory: totalMemory)
            return app
        }
        .sorted { ($0.impact, $1.name) > ($1.impact, $0.name) }
    }

    private static func displayName(ofBundle path: String) -> String {
        let file = path.split(separator: "/").last.map(String.init) ?? path
        return file.hasSuffix(".app") ? String(file.dropLast(4)) : file
    }
}
