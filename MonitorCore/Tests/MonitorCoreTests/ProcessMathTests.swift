import Testing
@testable import MonitorCore

@Suite struct ProcessMathTests {
    func sample(pid: Int32 = 10, name: String = "Safari", path: String = "/Applications/Safari.app/Contents/MacOS/Safari",
                cpuNs: UInt64, energyNJ: UInt64 = 0, read: UInt64 = 0, written: UInt64 = 0) -> ProcessSample {
        ProcessSample(pid: pid, name: name, path: path, cpuTimeNs: cpuNs, footprint: 200, threads: 7,
                      diskBytesRead: read, diskBytesWritten: written, energyNJ: energyNJ)
    }

    @Test func machTicksConvertWithTimebase() {
        // Apple Silicon timebase is 125/3: 24 ticks = 1000 ns.
        #expect(MachTime.nanoseconds(ticks: 24, numer: 125, denom: 3) == 1000)
        #expect(MachTime.nanoseconds(ticks: 1000, numer: 1, denom: 1) == 1000)
    }

    @Test func cpuIsCoresBusyOverElapsedTime() {
        let a = sample(cpuNs: 1_000_000_000)
        let b = sample(cpuNs: 4_000_000_000)
        let usage = ProcessUsage(from: a, to: b, seconds: 2)
        #expect(usage.cpuCores == 1.5) // 3 s of CPU in 2 s = 150% of one core
    }

    @Test func ratesForDiskAndEnergy() {
        let a = sample(cpuNs: 0, energyNJ: 0, read: 1000, written: 0)
        let b = sample(cpuNs: 0, energyNJ: 4_000_000_000, read: 5000, written: 2000)
        let usage = ProcessUsage(from: a, to: b, seconds: 2)
        #expect(usage.diskReadPerSecond == 2000)
        #expect(usage.diskWritePerSecond == 1000)
        #expect(usage.watts == 2)
    }

    @Test func newProcessHasZeroRatesButCurrentMemory() {
        let usage = ProcessUsage(from: nil, to: sample(cpuNs: 9_000_000_000), seconds: 1)
        #expect(usage.cpuCores == 0)
        #expect(usage.memory == 200)
        #expect(usage.threads == 7)
    }

    @Test func reusedPidIsTreatedAsNewProcess() {
        let old = sample(name: "old", cpuNs: 5_000_000_000)
        let reused = sample(name: "new", cpuNs: 6_000_000_000)
        #expect(ProcessUsage(from: old, to: reused, seconds: 1).cpuCores == 0)
    }

    @Test func appBundleIsOutermostAppInPath() {
        #expect(AppGrouping.bundlePath(forExecutable: "/Applications/Safari.app/Contents/MacOS/Safari") == "/Applications/Safari.app")
        #expect(AppGrouping.bundlePath(forExecutable:
            "/Applications/Google Chrome.app/Contents/Frameworks/Google Chrome Framework.framework/Helpers/Google Chrome Helper (Renderer).app/Contents/MacOS/Google Chrome Helper (Renderer)")
            == "/Applications/Google Chrome.app")
        #expect(AppGrouping.bundlePath(forExecutable: "/usr/sbin/mDNSResponder") == nil)
    }

    @Test func helpersAreGroupedUnderTheirAppAndSortedByImpact() {
        let processes = [
            ProcessUsage(pid: 1, name: "Chrome", path: "/Applications/Chrome.app/Contents/MacOS/Chrome", cpuCores: 0.2, memory: 100, threads: 10),
            ProcessUsage(pid: 2, name: "Chrome Helper", path: "/Applications/Chrome.app/Contents/Frameworks/H.app/Contents/MacOS/H", cpuCores: 0.6, memory: 300, threads: 5),
            ProcessUsage(pid: 3, name: "mds", path: "/usr/libexec/mds", cpuCores: 0.1, memory: 50, threads: 3),
        ]
        let apps = AppGrouping.group(processes, coreCount: 10, totalMemory: 1000)
        #expect(apps.map(\.name) == ["Chrome", "mds"])
        #expect(apps[0].pids == [1, 2])
        #expect(apps[0].cpuCores == 0.8)
        #expect(apps[0].memory == 400)
        #expect(apps[0].threads == 15)
    }

    @Test func impactWeighsProcessorShareAndMemoryShare() {
        // 0.6 * (cpuCores / cores) + 0.4 * (memory / total)
        #expect(AppGrouping.impact(cpuCores: 5, memory: 500, coreCount: 10, totalMemory: 1000) == 0.5)
    }
}
