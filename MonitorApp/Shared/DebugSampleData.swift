#if DEBUG
import Foundation
import MonitorCore

/// Debug-only: `--render-snapshots <dir> --sample-data` fills the store with invented readings, so
/// published screenshots never show which apps the person building them has running.
@MainActor
enum DebugSampleData {
    static var isRequested: Bool { ProcessInfo.processInfo.arguments.contains("--sample-data") }

    static func fill(_ store: Store) {
        let context = AppContext.current
        func bytes(_ share: Double) -> UInt64 { UInt64(Double(context.totalMemory) * share) }
        let pages = VMPageCounts(pageSize: 1, internalPages: bytes(0.41), purgeable: 0, external: bytes(0.2),
                                 wired: bytes(0.09), compressor: bytes(0.04), free: bytes(0.26))
        store.apply(.fast(FastReading(
            cpu: CPUUsage(total: CPULoad(user: 0.17, system: 0.06), cores: []),
            memory: MemoryUsage(pages: pages, totalBytes: context.totalMemory),
            network: NetworkRate(bytesInPerSecond: 2_400_000, bytesOutPerSecond: 310_000),
            requested: [.cpu, .memory, .network])))
        store.apply(.slow(SlowReading(
            battery: BatteryStatus(powerSource: ["Type": "InternalBattery", "Current Capacity": 82, "Max Capacity": 100]),
            storage: StorageUsage(total: 994_000_000_000, available: 455_000_000_000),
            gpu: GPUUsage(fraction: 0.22), requested: [.battery, .storage, .gpu])))
        store.apply(.sensors(SensorReadings(
            temperatures: [TemperatureReading(key: "Tp09", category: .cpu, celsius: 54)],
            fans: [FanReading(index: 0, rpm: 1400, minRPM: 1200, maxRPM: 5800)])))

        // An empty snapshot first drops the history of any live reading.
        store.apply(.processes(ProcessSnapshot(processes: [], apps: [], unreadableCount: 0)))
        for step in 0..<24 {
            let wave = 1 + 0.35 * sin(Double(step) / 2.3) + 0.2 * sin(Double(step) * 1.7)
            let processes = processes(context: context, wave: wave)
            store.apply(.processes(ProcessSnapshot(
                processes: processes,
                apps: AppGrouping.group(processes, coreCount: context.coreCount, totalMemory: context.totalMemory),
                unreadableCount: 214)))
        }
    }

    private static func processes(context: AppContext, wave: Double) -> [ProcessUsage] {
        // Name, executable, share of the machine's processor and memory, processes, threads, MB/s, watts.
        let apps: [(String, String, Double, Double, Int, Int, Double, Double)] = [
            ("Safari", "/System/Cryptexes/App/System/Applications/Safari.app", 0.074, 0.094, 9, 12, 1.8, 2.1),
            ("Photos", "/System/Applications/Photos.app", 0.043, 0.052, 2, 18, 3.6, 1.2),
            ("Music", "/System/Applications/Music.app", 0.012, 0.031, 2, 16, 0.2, 0.4),
            ("Maps", "/System/Applications/Maps.app", 0.009, 0.028, 1, 21, 0.1, 0.3),
            ("Mail", "/System/Applications/Mail.app", 0.004, 0.022, 2, 11, 0.3, 0.2),
            ("Calendar", "/System/Applications/Calendar.app", 0.002, 0.014, 1, 9, 0, 0.1),
            ("Notes", "/System/Applications/Notes.app", 0.001, 0.011, 1, 8, 0, 0.1),
            ("Preview", "/System/Applications/Preview.app", 0.001, 0.008, 1, 7, 0, 0),
        ]
        var result: [ProcessUsage] = []
        var pid: Int32 = 99_100
        for (name, bundle, cpu, memory, count, threads, disk, watts) in apps {
            for _ in 0..<count {
                let part = Double(count)
                result.append(ProcessUsage(
                    pid: pid, name: name, path: "\(bundle)/Contents/MacOS/\(name)",
                    cpuCores: cpu * wave * Double(context.coreCount) / part,
                    memory: UInt64(memory * Double(context.totalMemory) / part), threads: threads,
                    diskReadPerSecond: disk * 1_048_576 / part, watts: watts / part))
                pid += 1
            }
        }
        // The monitor itself, with its measured cost while the window is open (docs/performance.md).
        result.append(ProcessUsage(pid: getpid(), name: "Mac Stats", path: Bundle.main.executablePath ?? "",
                                   cpuCores: 0.015, memory: 50 << 20, threads: 8, watts: 0.01))
        return result
    }
}
#endif
