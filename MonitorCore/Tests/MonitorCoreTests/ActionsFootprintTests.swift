import Foundation
import Testing
@testable import MonitorCore

@Suite struct ForceQuitTests {
    func app(pids: [Int32], bundle: String? = "/Applications/A.app") -> AppUsage {
        AppUsage(id: bundle ?? "/usr/bin/a", name: "A", bundlePath: bundle, pids: pids, cpuCores: 0, memory: 0, threads: 0,
                 diskReadPerSecond: 0, diskWritePerSecond: 0, watts: 0, impact: 0)
    }

    @Test func guiAppIsTerminatedThroughAppKit() {
        let target = ForceQuitTarget.resolve(app(pids: [50, 10]), ownPid: 1) { $0 == 10 }
        #expect(target == .terminateApp(pid: 10))
    }

    @Test func otherProcessesAreKilledBySignal() {
        let target = ForceQuitTarget.resolve(app(pids: [50, 10], bundle: nil), ownPid: 1) { _ in false }
        #expect(target == .kill(pids: [10, 50]))
    }

    @Test func theMonitorNeverForceQuitsItself() {
        #expect(ForceQuitTarget.resolve(app(pids: [7, 8]), ownPid: 8) { _ in true } == .refuse)
    }

    @Test func showInFinderUsesTheBundleElseTheExecutable() {
        #expect(app(pids: [1]).finderPath(executable: "/Applications/A.app/Contents/MacOS/A") == "/Applications/A.app")
        #expect(app(pids: [1], bundle: nil).finderPath(executable: "/usr/bin/a") == "/usr/bin/a")
        #expect(app(pids: [1], bundle: nil).finderPath(executable: "") == nil)
    }
}

@Suite struct FootprintTests {
    let en = Locale(identifier: "en_US")

    @Test func summaryFormatsOwnUsageAndChecksTheWindowBudget() {
        let usage = ProcessUsage(pid: 1, name: "Mac Stats", path: "", cpuCores: 0.004, memory: 38 << 20, threads: 9, watts: 0.01)
        let summary = FootprintSummary(usage: usage, locale: en)
        #expect(summary.cpuText == "0.4%")
        #expect(summary.memoryText == "38 MB")
        #expect(summary.energy == .veryLow)
        #expect(summary.withinBudget)
    }

    @Test func overThreePercentOfACoreIsOverBudget() {
        let usage = ProcessUsage(pid: 1, name: "x", path: "", cpuCores: 0.05, memory: 1, threads: 1, watts: 0.5)
        let summary = FootprintSummary(usage: usage, locale: en)
        #expect(!summary.withinBudget)
        #expect(summary.energy == .moderate)
    }
}
