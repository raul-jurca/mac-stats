import Foundation

/// How "Force Quit" ends an app.
public enum ForceQuitTarget: Equatable, Sendable {
    /// A GUI app: `NSRunningApplication.forceTerminate()`, which also ends its helpers.
    case terminateApp(pid: Int32)
    /// Background processes: SIGKILL to each of the app's pids (only the user's own succeed).
    case kill(pids: [Int32])
    /// Never force-quit the monitor itself from its own window.
    case refuse

    public static func resolve(_ app: AppUsage, ownPid: Int32, isRunningApp: (Int32) -> Bool) -> ForceQuitTarget {
        if app.pids.contains(ownPid) { return .refuse }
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
