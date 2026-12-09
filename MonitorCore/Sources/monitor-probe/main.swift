import Darwin
import Foundation
import MonitorCore

// Phase 0 probe: checks every data source on this Mac and reports works / limited / no data,
// with the time each read costs. `monitor-probe --budget SECONDS` instead measures the
// probe's own processor and memory use while running the fast tier every second.

func timed<T>(_ body: () -> T) -> (T, Double) {
    let start = ContinuousClock.now
    let value = body()
    let elapsed = start.duration(to: .now)
    return (value, Double(elapsed.components.attoseconds) / 1e15 + Double(elapsed.components.seconds) * 1000)
}

func row(_ name: String, _ status: String, _ ms: Double, _ detail: String) {
    let padded = name.padding(toLength: 16, withPad: " ", startingAt: 0)
    let state = status.padding(toLength: 13, withPad: " ", startingAt: 0)
    print("\(padded)\(state)\(String(format: "%7.2f ms", ms))  \(detail)")
}

func ownUsage() -> (cpuSeconds: Double, footprint: UInt64) {
    var usage = rusage_info_v6()
    _ = withUnsafeMutablePointer(to: &usage) {
        $0.withMemoryRebound(to: rusage_info_t?.self, capacity: 1) { proc_pid_rusage(getpid(), RUSAGE_INFO_V6, $0) }
    }
    var timebase = mach_timebase_info_data_t()
    mach_timebase_info(&timebase)
    let ns = MachTime.nanoseconds(ticks: usage.ri_user_time + usage.ri_system_time, numer: timebase.numer, denom: timebase.denom)
    return (Double(ns) / 1e9, usage.ri_phys_footprint)
}

func report() {
    print("Data source probe — macOS \(ProcessInfo.processInfo.operatingSystemVersionString), \(ProcessInfo.processInfo.processorCount) cores\n")
    print("SOURCE          STATUS        COST       RESULT")

    let cpu = CPUSampler()
    _ = cpu.sample()
    let network = NetworkSampler()
    _ = network.sample()
    let processes = ProcessSampler()
    let (_, firstProcessMs) = timed { processes.sample() }
    Thread.sleep(forTimeInterval: 1)

    let (cpuUsage, cpuMs) = timed { cpu.sample() }
    row("Processor", cpuUsage == nil ? "NO DATA" : "works", cpuMs,
        cpuUsage.map { "total \(Format.percent($0.total.total)) (user \(Format.percent($0.total.user)), system \(Format.percent($0.total.system))), \($0.cores.count) cores" } ?? "")

    let (memory, memoryMs) = timed { MemorySampler().sample() }
    row("Memory", memory == nil ? "NO DATA" : "works", memoryMs,
        memory.map { "used \(Format.bytes($0.used)) of \(Format.bytes($0.total)) (app \(Format.bytes($0.app)), wired \(Format.bytes($0.wired)), compressed \(Format.bytes($0.compressed)))" } ?? "")

    let (rate, networkMs) = timed { network.sample() }
    row("Network", rate == nil ? "NO DATA" : "works", networkMs,
        rate.map { "in \(Format.rate(bytesPerSecond: $0.bytesInPerSecond)), out \(Format.rate(bytesPerSecond: $0.bytesOutPerSecond))" } ?? "")

    let (battery, batteryMs) = timed { BatterySampler().sample() }
    row("Battery", battery == nil ? "NO DATA" : "works", batteryMs,
        battery.map { "\(Format.percent($0.fraction)), \($0.isCharging ? "charging" : "not charging"), \($0.onExternalPower ? "AC" : "battery"), cycles \($0.cycleCount.map(String.init) ?? "?")" } ?? "no internal battery")

    let (storage, storageMs) = timed { StorageSampler().sample() }
    row("Storage", storage == nil ? "NO DATA" : "works", storageMs,
        storage.map { "used \(Format.bytes($0.used)) of \(Format.bytes($0.total)) (\(Format.percent($0.fraction)))" } ?? "")

    let (snapshot, processMs) = timed { processes.sample() }
    if let snapshot {
        let total = snapshot.processes.count + snapshot.unreadableCount
        let status = snapshot.unreadableCount == 0 ? "works" : "LIMITED"
        row("Processes", status, processMs,
            "\(snapshot.processes.count) of \(total) readable (\(snapshot.unreadableCount) need root), first read \(String(format: "%.1f", firstProcessMs)) ms")
        for app in snapshot.apps.prefix(7) {
            print(String(repeating: " ", count: 41) + "· \(app.name): cpu \(String(format: "%.0f", app.cpuCores * 100))%, mem \(Format.bytes(app.memory)), \(String(format: "%.2f", app.watts)) W, \(app.pids.count) proc")
        }
    } else {
        row("Processes", "NO DATA", processMs, "")
    }

    let (gpu, gpuMs) = timed { GPUSampler().sample() }
    row("Graphics", gpu == nil ? "NO DATA" : "works*", gpuMs, gpu.map { "utilization \(Format.percent($0.fraction))" } ?? "")

    let sensors = SMCSensorSampler()
    let (firstSensors, discoverMs) = timed { sensors.sample() }
    let (readings, sensorMs) = timed { sensors.sample() }
    if let readings = readings ?? firstSensors {
        let averages = TemperatureCategory.allCases.compactMap { c in readings.average(c).map { "\(c.rawValue) \(Format.celsius($0))" } }
        row("Temperature", readings.temperatures.isEmpty ? "NO DATA" : "works*", sensorMs,
            "\(readings.temperatures.count) sensors: \(averages.joined(separator: ", ")); key discovery \(String(format: "%.0f", discoverMs)) ms once")
        row("Fans", readings.fans.isEmpty ? "NO DATA" : "works*", 0,
            readings.fans.isEmpty ? "no fans reported" : readings.fans.map { "fan \($0.index): \(Int($0.rpm)) rpm (\(Int($0.minRPM ?? 0))–\(Int($0.maxRPM ?? 0)))" }.joined(separator: ", "))
    } else {
        row("Temperature", "NO DATA", sensorMs, "SMC not reachable")
        row("Fans", "NO DATA", 0, "SMC not reachable")
    }
    row("Per-app network", "NOT TRIED", 0, "no public API; deferred past v1 (plan, section 8)")
    print("\n* undocumented source: may break between macOS releases")
}

func budget(seconds: Int, withProcesses: Bool) {
    let cpu = CPUSampler(), memory = MemorySampler(), network = NetworkSampler()
    let processes = ProcessSampler()
    let start = ownUsage()
    for _ in 0..<seconds {
        _ = cpu.sample(); _ = memory.sample(); _ = network.sample()
        if withProcesses { _ = processes.sample() }
        Thread.sleep(forTimeInterval: 1)
    }
    let end = ownUsage()
    let cpuPercent = (end.cpuSeconds - start.cpuSeconds) / Double(seconds) * 100
    print("Fast tier\(withProcesses ? " + processes" : "") at 1 s for \(seconds) s: \(String(format: "%.3f", cpuPercent))% of one core, footprint \(Format.bytes(end.footprint))")
}

func listSensors() {
    guard let readings = SMCSensorSampler(perCategory: .max).sample() else { return print("SMC not reachable") }
    for category in TemperatureCategory.allCases {
        let group = readings.temperatures.filter { $0.category == category }
        print("\(category.rawValue) (\(group.count)): " + group.map { "\($0.key)=\(Int($0.celsius))" }.joined(separator: " "))
    }
}

/// Runs the real scheduler with live readers for each section 5 scenario and reports its cost.
func engine(seconds: Int) {
    final class Counter: @unchecked Sendable {
        let lock = NSLock()
        var counts: [String: Int] = [:]
        func add(_ reading: Reading) {
            let name = switch reading {
            case .fast: "fast"
            case .slow: "slow"
            case .sensors: "sensors"
            case .processes: "processes"
            }
            lock.withLock { counts[name, default: 0] += 1 }
        }
    }
    let scenarios: [(String, Demand)] = [
        ("Menu bar only", Demand(menuBar: Metric.defaultMenuBar, window: .closed, windowBar: Metric.defaultWindowBar, pauseWhenHidden: true)),
        ("Window open", Demand(menuBar: Metric.defaultMenuBar, window: .visible, windowBar: Metric.defaultWindowBar, pauseWhenHidden: true)),
        ("Window hidden, paused", Demand(menuBar: Metric.defaultMenuBar, window: .hidden, windowBar: Metric.defaultWindowBar, pauseWhenHidden: true)),
    ]
    for (name, demand) in scenarios {
        let counter = Counter()
        let scheduler = Scheduler { counter.add($0) }
        let start = ownUsage()
        scheduler.update(demand, fastInterval: .one)
        Thread.sleep(forTimeInterval: Double(seconds))
        scheduler.stop()
        let end = ownUsage()
        let cpuPercent = (end.cpuSeconds - start.cpuSeconds) / Double(seconds) * 100
        let counts = counter.lock.withLock { counter.counts.sorted { $0.key < $1.key }.map { "\($0.key) \($0.value)" } }
        print("\(name.padding(toLength: 22, withPad: " ", startingAt: 0)) \(String(format: "%.3f", cpuPercent))% of one core, footprint \(Format.bytes(end.footprint)), readings: \(counts.joined(separator: ", "))")
    }
}

let args = CommandLine.arguments
if let index = args.firstIndex(of: "--engine"), index + 1 < args.count, let seconds = Int(args[index + 1]) {
    engine(seconds: seconds)
} else if args.contains("--sensors") {
    listSensors()
} else if let index = args.firstIndex(of: "--budget"), index + 1 < args.count, let seconds = Int(args[index + 1]) {
    budget(seconds: seconds, withProcesses: false)
    budget(seconds: seconds, withProcesses: true)
} else {
    report()
}
