import Foundation
import Testing
@testable import MonitorCore

@Suite struct ForceQuitTests {
    func app(pids: [Int32], bundle: String? = "/Applications/A.app", id: String = "/Users/me/bin/a") -> AppUsage {
        AppUsage(id: bundle ?? id, name: "A", bundlePath: bundle, pids: pids, cpuCores: 0, memory: 0, threads: 0,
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

    @Test func sessionAndSystemProcessesAreRefused() {
        // loginwindow: force-terminating it logs the user out at once.
        #expect(ForceQuitTarget.resolve(app(pids: [5], bundle: "/System/Library/CoreServices/loginwindow.app"), ownPid: 1) { _ in true } == .refuse)
        #expect(ForceQuitTarget.resolve(app(pids: [5], bundle: nil, id: "/usr/libexec/trustd"), ownPid: 1) { _ in false } == .refuse)
        #expect(ForceQuitTarget.resolve(app(pids: [5], bundle: nil, id: "/System/Library/PrivateFrameworks/X.framework/x"), ownPid: 1) { _ in false } == .refuse)
        #expect(ForceQuitTarget.resolve(app(pids: [5], bundle: nil, id: "/sbin/launchd"), ownPid: 1) { _ in false } == .refuse)
    }

    @Test func appleAppsTheUserOpensCanStillBeForceQuit() {
        #expect(ForceQuitTarget.resolve(app(pids: [5], bundle: "/System/Applications/Mail.app"), ownPid: 1) { _ in true } == .terminateApp(pid: 5))
        #expect(ForceQuitTarget.resolve(app(pids: [5], bundle: "/System/Library/CoreServices/Finder.app"), ownPid: 1) { _ in true } == .terminateApp(pid: 5))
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

@Suite struct ForceQuitRequestTests {
    func app(pids: [Int32], bundle: String? = "/Applications/A.app") -> AppUsage {
        AppUsage(id: bundle ?? "/Users/me/bin/a", name: "A", bundlePath: bundle, pids: pids, cpuCores: 0, memory: 0, threads: 0,
                 diskReadPerSecond: 0, diskWritePerSecond: 0, watts: 0, impact: 0)
    }

    @Test func confirmingTheSameAppKeepsTheTarget() {
        let times: [Int32: UInt64] = [10: 100, 50: 500]
        let request = ForceQuitRequest(app: app(pids: [10, 50]), ownPid: 1, isRunningApp: { $0 == 10 }, startTime: { times[$0] })
        #expect(request.confirmed(startTime: { times[$0] }) == .terminateApp(pid: 10))
    }

    @Test func anAppThatExitedBeforeConfirmingIsNotTouched() {
        let request = ForceQuitRequest(app: app(pids: [10]), ownPid: 1, isRunningApp: { _ in true }, startTime: { _ in 100 })
        #expect(request.confirmed(startTime: { _ in nil }) == nil)
    }

    @Test func aReusedPidIsNotKilled() {
        let before: [Int32: UInt64] = [10: 100, 50: 500]
        let after: [Int32: UInt64] = [10: 100, 50: 999] // pid 50 now belongs to another process
        let request = ForceQuitRequest(app: app(pids: [10, 50], bundle: nil), ownPid: 1, isRunningApp: { _ in false }, startTime: { before[$0] })
        #expect(request.confirmed(startTime: { after[$0] }) == .kill(pids: [10]))
    }

    @Test func theRequestKeepsTheAppItWasMadeFor() {
        let request = ForceQuitRequest(app: app(pids: [10]), ownPid: 1, isRunningApp: { _ in true }, startTime: { _ in 1 })
        #expect(request.appID == "/Applications/A.app")
        #expect(request.name == "A")
    }

    @Test func aRefusedAppHasNothingToConfirm() {
        let request = ForceQuitRequest(app: app(pids: [1]), ownPid: 1, isRunningApp: { _ in true }, startTime: { _ in 1 })
        #expect(request.confirmed(startTime: { _ in 1 }) == nil)
    }
}

@Suite struct ProcessIdentityTests {
    @Test func ownProcessHasAStableStartTimeAndAMissingPidHasNone() {
        let own = ProcessIdentity.startTime(pid: getpid())
        #expect(own != nil)
        #expect(ProcessIdentity.startTime(pid: getpid()) == own)
        #expect(ProcessIdentity.startTime(pid: 999_999) == nil)
    }
}
