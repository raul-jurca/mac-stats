import Darwin
import Foundation

/// How "Force Quit" ends an app.
public enum ForceQuitTarget: Equatable, Sendable {
    /// A GUI app: `NSRunningApplication.forceTerminate()`, which also ends its helpers.
    case terminateApp(pid: Int32)
    /// Background processes: SIGKILL to each of the app's pids (only the user's own succeed).
    case kill(pids: [Int32])
    /// Never force-quit the monitor itself from its own window.
    case refuse

    /// Locations of the system's own processes (loginwindow, WindowServer, daemons). Ending one
    /// can log the user out or destabilise the session, so the window refuses; Activity Monitor
    /// remains available for that. Apple apps the user opens (/System/Applications) are allowed.
    static let protectedPrefixes = ["/System/Library/", "/System/iOSSupport/", "/usr/", "/bin/", "/sbin/", "/Library/Apple/"]
    /// Relaunched by the system at once, and the usual thing to force quit when it hangs.
    static let allowedSystemApps: Set<String> = ["/System/Library/CoreServices/Finder.app"]

    public static func isProtected(_ app: AppUsage) -> Bool {
        let path = app.bundlePath ?? app.id
        if allowedSystemApps.contains(path) { return false }
        return protectedPrefixes.contains { path.hasPrefix($0) }
    }

    public static func resolve(_ app: AppUsage, ownPid: Int32, isRunningApp: (Int32) -> Bool) -> ForceQuitTarget {
        if app.pids.contains(ownPid) || isProtected(app) { return .refuse }
        if app.bundlePath != nil, isRunningApp(app.mainPid) { return .terminateApp(pid: app.mainPid) }
        return .kill(pids: app.pids.sorted())
    }
}

extension AppUsage {
    /// What "Show in Finder" reveals: the app bundle, else the executable; nil when unknown.
    public func finderPath(executable: String) -> String? {
        bundlePath ?? (executable.isEmpty ? nil : executable)
    }
}

/// The "Monitor footprint" card: the monitor's own use, against the window-open budget
/// (plan section 5: under 3% of one core).
public struct FootprintSummary: Equatable, Sendable {
    public enum Energy: Equatable, Sendable { case veryLow, low, moderate }

    public static let windowBudgetCores = 0.03

    public var cpuText: String
    public var memoryText: String
    public var energy: Energy
    public var withinBudget: Bool

    public init(usage: ProcessUsage, locale: Locale = .autoupdatingCurrent) {
        cpuText = Format.decimal(usage.cpuCores * 100, digits: 1, locale: locale) + "%"
        memoryText = Format.decimal(Double(usage.memory) / Format.mebibyte, digits: 0, locale: locale) + " MB"
        energy = usage.watts < 0.05 ? .veryLow : usage.watts < 0.2 ? .low : .moderate
        withinBudget = usage.cpuCores < Self.windowBudgetCores
    }
}

/// A force quit the user asked for: the target captured when the button was pressed, with
/// each process's start time, so confirming later can never hit a different process.
public struct ForceQuitRequest: Equatable, Sendable {
    public let appID: String
    public let name: String
    public let target: ForceQuitTarget
    let startTimes: [Int32: UInt64]

    public init(app: AppUsage, ownPid: Int32, isRunningApp: (Int32) -> Bool, startTime: (Int32) -> UInt64?) {
        appID = app.id
        name = app.name
        target = ForceQuitTarget.resolve(app, ownPid: ownPid, isRunningApp: isRunningApp)
        var times: [Int32: UInt64] = [:]
        for pid in app.pids { times[pid] = startTime(pid) }
        startTimes = times
    }

    /// The target, limited to processes that are still the ones captured (same pid and start
    /// time); nil when nothing is left to end.
    public func confirmed(startTime: (Int32) -> UInt64?) -> ForceQuitTarget? {
        func unchanged(_ pid: Int32) -> Bool {
            guard let then = startTimes[pid], let now = startTime(pid) else { return false }
            return then == now
        }
        switch target {
        case .refuse:
            return nil
        case .terminateApp(let pid):
            return unchanged(pid) ? target : nil
        case .kill(let pids):
            let remaining = pids.filter(unchanged)
            return remaining.isEmpty ? nil : .kill(pids: remaining)
        }
    }
}

public enum ProcessIdentity {
    /// The process's start time (mach absolute), or nil when the pid does not exist or cannot
    /// be read. Together with the pid it identifies one process.
    public static func startTime(pid: Int32) -> UInt64? {
        var usage = rusage_info_v6()
        let ok = withUnsafeMutablePointer(to: &usage) {
            $0.withMemoryRebound(to: rusage_info_t?.self, capacity: 1) {
                proc_pid_rusage(pid, RUSAGE_INFO_V6, $0)
            }
        }
        return ok == 0 ? usage.ri_proc_start_abstime : nil
    }
}
